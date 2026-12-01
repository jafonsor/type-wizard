Type: prototype
Status: resolved
Blocked by:

# Space theme

## Question

What does changing the game's theme to space cover, and how does it look?

- How the Player, ordinary Enemies, Mini-bosses, Bosses, Power Enemies, Bolt-marked Enemies, Shots, Plus Signs, Bombs and the background appear.
- Whether any names change, including the game's name (Type Wizard) and glossary terms.
- What a Bolt looks like.
- Which shape and colour rules change (square Enemies, Tier colours, the diamond and hexagon from "Bosses and Mini-bosses").

## Answer

Agreed with the owner, 2026-11-30, on look D (Pixel fleet) of the [prototype](../prototypes/17-space-theme/index.html), with the small pixel text.

### Pixel art

- One game pixel, 0.0625 world units, for everything in the game view: ships, squares, text, Cursor, rings, particles, icons and the Charge. Squares of six pixels or more lose one pixel at each corner.
- Text is the Spleen 8x16 bitmap font (BSD 2-Clause, [licence](../prototypes/17-space-theme/spleen-LICENSE)), one font pixel to one game pixel. Letters are about today's height and Words about 7% narrower.

### How things look

| Thing | Look |
|---|---|
| Background | Dark, with sparse still stars in place of the dot grid |
| Player | A white ship with a blue engine that eases round to face its Focus |
| Enemy | A dart in the Stage's colour, pointing at the Player |
| Mini-boss, Boss | The diamond and hexagon, as hulls |
| Power Enemy | A dart in a ring of the Power's colour, with the Power's icon above it |
| Bolt Enemy | A dart with a hex nut above it |
| Bolt | A hex nut; hex nuts fly to the Player where Plus Signs would |
| Comet | A round head carrying its kind's icon, with a trail of shrinking squares: Shockwave violet, Freeze ice blue, Jackpot gold. A Typo turns it grey and removes the icon |
| Frozen Enemy | An ice-blue hexagon around it |
| Enemy under a Jackpot | Four gold diamonds around it |
| Shot, Plus Sign | As today, in pixels |
| Bomb | An orange ring of squares for the range; expanding rings for the blast |
| Comet burst, reach circles | Rings of squares |
| Charge | 40 squares, 10 to a Charge Level, in the Level's colour; the Sticky Fill as faded squares |

- Each effect has one icon and colour, shared by Power and Comet: heart (restore a Life), snowflake (freeze), outward arrows (push back, Shockwave), ×2 (double Points, Jackpot).
- The Stage colours do not change.

### Motion

- Calm: stars, engine flames and Comet trails are still, and nothing spins.
- The Power ring, the Boss's core and the Jackpot diamonds fade in and out about every 3 seconds.
- Starting values: Shot 0.3 s, Comet burst and Bomb blast 1.5 s, pieces of a destroyed Enemy 0.7 s.

### Names

All names stay: "Type Wizard" and every glossary term.

### Rejected

Vector lines (A), pixel invaders with a creature per Stage (B: the creatures and the busy animation), deep space with glows and asteroids (C), pixels of 0.083 and 0.125 units, a smooth font cut into pixels, and the larger 12x24 font.

### Rules this changes

- The Player and Enemies are no longer squares, and the dot grid goes.
- The monospace system font gives way to a bitmap font.
- A Power Enemy's symbol sits above it, not inside a square, replacing "Power Enemies" on that point.

Drawing all this is new work for the renderer: "Drawing the pixel art". The HUD, Lives and Streak Meter belong to "HUD and Round screens", and the Mini-boss and Boss details to "How Mini-bosses and Bosses look".

Glossary updated: Player, Enemy, Camera, Draw Order.

## Comments

- 2026-11-29, from the owner during "Points and the store": the theme of the game changes to space, and the Store's currency is called Bolts.
- 2026-11-29. From "Points and the store": a Bolt Enemy needs a mark that reads at a glance, distinct from a Power Enemy, and its reward should visibly be Bolts rather than Plus Signs. Prices and what a Store item is must be explainable by visual cues.
- 2026-11-29. From "Rewarding a steady pace": the theme has to cover the Charge bar at the bottom edge (4 segments, a solid and a paler Sticky Fill, a colour per Charge Level) and the reach circles around the Player. The prototype's colours are placeholders.
- 2026-11-29. From "Symbol and capital Enemies": the owner renamed Tier to Stage, the Shop to Trader Outpost and the Store to Hangar; Round stays. Comets are a new fast Enemy with three kinds (Shockwave, Freeze, Jackpot) that need telling apart, and a burst at their death.
- 2026-11-29. From "Symbol and capital Enemies": a Comet's range shows only as a burst after its Kill. Enemies stopped by a Freeze or caught by a Jackpot should read at a glance. A Shockwave pushes away from the Player.
- 2026-11-29. Prototype ready for the owner: [three looks](../prototypes/17-space-theme/index.html) (A Vector fleet, B Pixel invaders, C Deep space; `?variant=`, `&sheet=1` for the cast sheet). Waiting for the owner's verdict on the look, the names, the Bolt and the shape and colour rules.
- 2026-11-30, the owner on A to C: likes the pixelated design, not the space-invader creatures; the animations are too distracting; asked for a pixelated Vector fleet with slower animations. Added as look D (Pixel fleet), waiting for a verdict.
- 2026-11-30, the owner on D: make the Charge bar pixelated too. Done: framed pixel segments, the Sticky Fill as a dither.
- 2026-11-30, the owner on D: use the Pixel invaders Comets, in the Pixel fleet style. Done.
- 2026-11-30, the owner on D: build the Charge bar from squares, as in Pixel invaders. Done (replaces the framed segments and the dither): ten squares per Charge Level, the Sticky Fill as faded squares.
- 2026-11-30, the owner on D: some ships look strange pixelated; maybe raise the resolution. Done: ships, Comet heads and icons are finer, with a button comparing pixels of 0.0625 (new default), 0.083 and 0.125 world units. Rings, particles, stars and the Charge keep the 0.125 square.
- 2026-11-30. With the finer pixels, the dart also got a longer nose and an engine flame joined to the hull, so its direction reads at diagonal angles. Waiting for the owner's verdict on the size.
- 2026-11-30. Renderer cost of the finer pixels: a dart takes about four times as many squares at 0.0625 as at 0.125, so the game would likely draw sprites as images (a new renderer shape) and no longer as squares. Say so in the answer if a fine size wins.
- 2026-11-30, the owner on the fine pixels: likes it; every element should have this pixelation, squares included. Done: Fine (0.0625 world units) is the only size, and squares, Words, labels, Cursor, rings, particles, icons and the Charge are drawn in it, squares with stepped corners.
- 2026-11-30. Squares lose one pixel at each corner. Words are pixel letters too, rasterised from the monospace font at the same pixel (a Word is about 14 pixels tall); training wins over fun, so the owner should confirm they read well. In the game this needs a pixel glyph atlas as well as sprites drawn as images.
- 2026-11-30, the owner: the pixelated text looks bad. [Comparison](../prototypes/17-space-theme/text-comparison.png): mostly because a smooth font was cut into pixels (still bad at an even scale), plus an uneven 2.4 screen pixels per game pixel. Fonts drawn pixel by pixel (Spleen, BSD licence; VT323, OFL) are clean at a whole-number scale. Waiting for the owner's pick.
- 2026-11-30, the owner: row E reads well and looks pixelated, but may be too big. It is (letters about 40% taller and wider than today). The prototype now has a text button: Spleen 8x16 (default, about today's size), 12x24 (row E) and the smooth font.
