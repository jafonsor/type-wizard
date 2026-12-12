# 01 Audio menu

Type: grilling
Status: resolved
Blocked by: none

## Question

How does the player control sound in a game whose menus are typed words drawn on the canvas?

Decide with the user: the word that opens the menu on the start page; whether and how it opens during a Round (Escape menu, Break); the rows (master on/off, effects volume, typing sounds on/off, room for a later music row); **how a volume slider works when menus are typed** (words like `louder`/`softer`, steps of what size, arrow keys, click or drag on the bar, or a mix); what the player sees and hears when changing a row (a sample sound on slider change); where the values are saved (the player's save, so the deployed build keeps them) and what the defaults are; how the menu reads at 600x400 and interacts with the existing menu rules (README "Typed menus"). Cross-check against the code for how the start page and Escape menu are built.

## Answer

Settled with the user (all six proposals accepted, with one change: the audio rows live inside `settings`, not a separate word).

- **Entry.** `settings` on the start page, in both builds, opens the canvas **Settings menu** (player-facing; saved in the Save, so the deployed build has it). The local build's web **Settings page** moves to a new start-page word `tuning` (local only; `t` is free). ADR 0007 still holds for the web page. Hint line: "Type play, hangar or settings" (deployed), "...settings or tuning" (local). No entry during a Round or the Break: Escape (which abandons the Round) then `settings`. No in-Round mute; a speaker icon by the Menu control is a later idea, outside Sound.
- **Shape.** A plain list (not a ring) like the Hangar's frame, 22 units wide, scaled to fit through `menuScale` (reads at 600x400); `back` and Escape return to the start page. Rows: Sound (master on/off, word `sound`), Effects (volume bar, words `louder` and `quieter`), Typing (key-press sound on/off, word `typing`), and a free slot for a later Music row. First letters s, l, q, t, b are distinct. On/off rows use the Hangar's track-and-knob switch; the word or a click on the switch flips it.
- **Slider.** 10 steps (0 to 10, default 10); `louder` and `quieter` move one step per word typed; a click or drag on the bar sets the step; no arrow keys (menus never read them). At step 0 effects are silent, master stays on (so Music can play later).
- **Feedback.** Each volume step plays a sample Impact; typing switched on plays one key click; master switched on plays a short chime; switching off is silent. Menu words make the menu sounds as they are typed, unless typing sounds are off.
- **Saving.** Master, effects step and typing flag go in the Save, written at once on each change like the Hangar's edits. A missing field reads as master on, effects 10, typing on, so the Save's version stays 2. "Reset progress" keeps them. A Save from a newer build is read-only: the menu works, nothing is stored.
- **Glossary.** Added **Impact**, **Settings menu** and **Settings page**.
