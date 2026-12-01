# 16: Typed menus: start page and Break

**What to build:** The start page and the Break are pixel art on the game's canvas, moved through by typing words or clicking them.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 15, 16)

**Blocked by:** 11 (Extra Enemies and Furthest Stage), 14 (Capitals), 15 (Bosses and Breaks)

**Status:** ready-for-agent

- [ ] The menu rules of spec section 16 hold: distinct first characters, the ship turning to the word, a hint line, wrong letters in red, Tab dropping a word, Enter doing nothing, clicks doing what typing does
- [ ] Menu typing counts towards no Streak, Bonus, words per minute or Accuracy, and its Typos cost nothing
- [ ] The start page shows the 18 Stages with the Furthest Stage (gold once won), the title, Streak, Bonus and "Reset progress" (two clicks), with the words `play` and, in the local build only, `settings`
- [ ] A Break offers `next`, which starts the next Stage
- [ ] Escape does nothing on the start page and abandons the Round in a Break
- [ ] The Menu control is drawn on the canvas, and the `Words: N` line is gone
- [ ] The menu pixel shrinks only when a narrow window cannot fit a menu's width
- [ ] "CAPS LOCK IS ON" shows on menus
- [ ] The local Settings page stays an ordinary web page
- [ ] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [ ] Verified in a real browser against the built page
