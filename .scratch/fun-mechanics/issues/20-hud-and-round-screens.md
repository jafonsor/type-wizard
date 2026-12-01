Type: prototype
Status: resolved
Blocked by: 17

# HUD and Round screens

## Question

What do the screens of a Round show, and where?

- The HUD: Lives, Points and Bolts, Streak and Bonus, Stage progress, Bombs held, active effects and the Caps Lock warning, around the Charge bar.
- The Bomb Challenge: its 10 Words over the paused field, the live range circle and the blast.
- The Trader Outpost, the Hangar, winning, the start page's Furthest Stage and the Round Summary.

## Answer

Agreed with the owner, 2026-12-01, on layout D of the [prototype](../prototypes/20-hud-screens/index.html), which combines their picks from three layouts. After their last answers the prototype's field zoom and card positions changed; those two have not been seen by the owner.

### During play

| Where | What |
|---|---|
| Top centre | Menu, the Stage number in its colour, and the current Stage's progress: a segment per Wave, a mark per Mini-boss and a hexagon for the Boss, each lighting as it is reached |
| Top left | Points (large), Bolts with the hex nut, and two Bomb places, with "Enter" while one is held |
| Under the Player | Lives, one mark each, empty ones outlined |
| Above the Player | The Streak Meter as ten squares, the Bonus beside it |
| Bottom centre | The Charge, labelled "Charge", with the Streak above it |
| Bottom right | Each running Power or Comet timer (double Points, freeze) as its icon and a shrinking bar |
| Above the Charge | A red "CAPS LOCK IS ON" while it is on |

### Bomb Challenge

The HUD gives way to the paused, dimmed field: the title, the 10 Words in two rows of five above the Player (the current one marked, typed letters green), the range circle around the Player, the words per minute under it, and "A Typo sets it off at the lowest range" at the bottom. Then the blast, and play resumes.

### Menus

- Moving between screens is by typed word, as buying is. Clicking the word also works in the prototype.
- Every word on a screen starts with a different letter (case counts). From the first letter the ship turns to that word.
- Each menu has a line saying what to type.
- A wrong letter shows red and Tab drops a half-typed word. Menu typing counts towards nothing, as in "Upgrade stop or no stop" and "Points and the store".
- Enter does nothing on menus; in play it still fires a Bomb. Menu and Escape during play are unchanged.

| Screen | Shows | Words to move |
|---|---|---|
| Start page | The 18 Stages in a line with the Furthest Stage (gold once won, absent before the first Round), the title around the ship, Bolts under `hangar`, Streak and Bonus, "Reset progress" (two clicks) | `play`, `hangar`, `settings` (local build only) |
| Trader Outpost | A card per item around the ship (word, icon, name, effect, ranks, price or why it cannot be bought); Points and Lives under the ship | `next` starts the next Stage |
| Hangar | The same cards, Bolts under the ship; each owned Upgrade has an on/off switch, flipped by clicking it or typing its word capitalised | `back` |
| Winning | "Round won", the ship ringed by 18 darts in the Stage colours | `summary` |
| Round Summary | The Stages this Round passed in a line, how it ended, the Furthest Stage; large figures around the ship for Points, Bolts, words per minute, Accuracy, Kills, Longest Streak and Streak; the active Upgrades with Hangar and Outpost ranks | `again`, `hangar`, `start` |

The words that buy items are placeholders: "Words that buy items".

### Zoom

- Only the field is zoomed out: it is drawn one whole screen-pixel step smaller than the HUD and menus, so more of the world shows and ships and Words are smaller. The Lives and Streak Meter are drawn with the field.
- The Bomb's range stays 5 to 26.5 units.
- The view height in units and how pixels snap go to "Drawing the pixel art".

### Rejected

B's bottom console and ledgers; C's HUD (Streak ring, all 18 Stages during play, effects over the ship) and its Bomb Challenge; moving between screens by Enter and buttons; winning as a banner on the Round Summary; A's start page and table Round Summary; zooming out the menus.

### Rules this changes

- A Break ends on typing `next`, not on Enter ("Upgrade stop or no stop").
- Enter no longer plays again from the Round Summary, and its buttons become typed words.
- A won Round shows its own screen before the Round Summary.
- The HUD and menus have a larger pixel than the field, replacing "one game pixel for everything in the game view" ("Space theme").
- The widest Bomb no longer reaches the corners of the default view ("Bombs"): the view grows and the range does not.

Glossary updated: Round Summary, Phase.

## Comments

- The Charge bar and Power circles are settled in "Rewarding a steady pace", and buying by typing in "Upgrade stop or no stop".
- 2026-11-30. From "Space theme": everything in the game view is pixel art at one pixel size, with the Spleen 8x16 font; the Charge is 40 squares; a Bolt is a hex nut. The Lives row and Streak Meter were not drawn in its prototype. "Charge" is not a decided on-screen label.
- 2026-11-30. From "Balancing numbers": winning ends the Round, so there is no choice to continue and no pace suggestion. There are 18 Stages. The Furthest Stage shows on the start page and the Round Summary. Upgrades have up to 5 Trader Outpost ranks and 3 Hangar ranks, and prices rise with each purchase.
- 2026-11-30. From "Settings and saved progress": "Reset progress" (two clicks) moves to the start page; the Settings button exists only in a local build; the start page shows the win in place of the Furthest Stage number, and neither before the first Round. A local build also has a settings panel on the game page that pauses the Round.
- 2026-11-30. Prototype built, waiting for the owner to try it: [HUD and Round screens prototype](../prototypes/20-hud-screens/index.html) (throwaway, uncommitted; edit `template.html` and run `build.py` to change it). Every screen of the question in three layouts (`?v=`, `?s=`): A corners and cards, B a bottom console and ledgers, C around the ship. All layouts and numbers are proposals, not decisions; the words typed to buy are placeholders. Left out: the Camera, the real Wave and spawn rules, the settings panel.
- 2026-11-30, the owner on the three layouts: HUD, Stage progress and Bomb Challenge from A, with Points and Bolts moved to the top left beside the other items there, and Lives under the Player as in C. Trader Outpost and Hangar from C with A's cards, the ship pointing. Moving between screens by typed words, the ship pointing from the first letter. Winning from B. Not picked: the start page and the Round Summary.
- 2026-11-30, the owner: show hints on the menus saying to type the words, and zoom out.
- 2026-11-30. Added as layout D (default), waiting for a verdict. Every menu has a hint line; the Outpost is left by typing "next" (today's rule: a Break ends on Enter) and the Hangar by "back"; a Hangar switch flips by click or by typing the capitalised word. The view is one whole pixel step further out in every layout, and the prototype's widest Bomb range still reaches the corners. If the zoom is meant for the game view, it affects the view height, the Bomb's range numbers and the pixel size in "Drawing the pixel art". A button switches D's start page and Round Summary between A's and C's.
- 2026-12-01, the owner on D: keep both ways to flip a Hangar switch; zoom out only the field; keep the Bomb range; keep the "Charge" label; agrees with the suggestions on the rest (C's start page and Round Summary, typed "next" to leave the Outpost). Prototype updated: only the field is zoomed, the Bomb range is 5 to 26.5 units again, and the Outpost and Hangar cards are rearranged around the ship because they overlapped at the menus' original size. Checked by scripted typing and headless screenshots.
