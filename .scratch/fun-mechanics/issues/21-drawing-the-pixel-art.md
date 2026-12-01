Type: grilling
Status: resolved
Blocked by:

# Drawing the pixel art

## Question

How does the game draw the pixel art chosen in "Space theme"?

- The size of a game pixel across window sizes and screen densities: a fixed share of the world height (uneven when it is not a whole number of screen pixels) or snapped to whole screen pixels (varying with the window).
- Ships at any heading: images made in advance for a set of directions (64 in the prototype) or built from squares each frame, and what that costs the renderer.
- The bitmap font in the renderer's glyph atlas, and what narrower Words change in spawning, Visible Words and the Camera.
- Which sizes and colours stay settings, and what happens to those for the dot grid.
- Whether the stars move with the Camera as the dot grid does.
- Whether the Start, Settings and other non-game screens are pixel art too.

## Answer

Agreed with the owner, 2026-12-01.

### Pixels and view ([ADR 0008](../../../docs/adr/0008-fixed-view-with-blended-pixel-edges.md))

- Every screen shows the same field view from top to bottom, 35 units by default (today 26) and still a setting. Everything scales with the window, with no minimum size.
- A game pixel may cover a fractional number of screen pixels; its edges are blended over one screen pixel. The build checks early that text reads well on the owner's screens; the fallback is whole screen pixels with a view that varies by window.
- The HUD and menus have a fixed pixel, that of a 26-unit view (416 game pixels from top to bottom), whatever the view setting. It shrinks further only when a narrow window cannot fit a menu's width.
- At 35 units a Word is about 1/4 smaller than the HUD's text. On a window 860 pixels tall a letter is about 12 pixels wide and a capital 15 tall (today about 18 and 17). The owner has not seen this zoom: check it early in the build and lower the setting if Words feel small.

### Drawing

- Ships, Words and everything else move smoothly in screen pixels, not in steps of a game pixel.
- Each ship shape is made when the game starts as images for 64 directions and tinted with its colour. The plates and cores of a Mini-boss or Boss are separate images, so they can dim and shrink.
- The bitmap font replaces the monospace one. Spawning, Visible Words and the Camera follow the size of the drawn text (a letter 0.5 units wide, a 12-letter Word 6 units).
- The stars are fixed in the world, so they shift when the Camera slides, in one layer with no parallax.

### Screens

- The start page, Trader Outpost, Hangar, winning screen, Round Summary and paused notice are pixel art on the game's canvas.
- The local-only Settings page, its panel and button, and the "game cannot be drawn" error stay ordinary web page elements.

### Colours and settings

- Each of the six Stage colours covers three Stages in order: 1 to 3 in the first, up to 16 to 18 in the last.
- Today's colour settings stay, and the dot grid's colour becomes the star colour. New art colours and all art sizes are fixed in code. The view height is the one size setting.

### Balance

- The longer approach at 35 units (about 5 to 9 s from spawn to the Player) is accepted, with speeds and other numbers unchanged. The Bomb's range stays 5 to 26.5 units.
- The [balancing model rerun at both heights](../prototypes/18-balancing/viewcmp.py) (no Typos, Waves, Powers, Comets, Bombs or Upgrades; 120 Rounds each):

| Typing speed | Last Stage at 26 | Last Stage at 35 | Most Enemies at once, 26 / 35 |
|---|---|---|---|
| 20 wpm | 2.1 | 2.6 | 8 / 9 |
| 40 wpm | 5.1 | 5.5 | 8 / 9 |
| 100 wpm | 12.9 | 12.9 | 11 / 11 |
| 150 wpm | 16.0 | 16.1 | 16 / 23 |
| 200 wpm | 18.0, none win | 18.0, 23% win | 20 / 33 |

### Rejected

Whole screen pixels and unblended fractional pixels, movement in whole game pixels, ships built from squares each frame, Stage colours cycling or blended into 18 shades, screen-fixed stars, web page menus, settings for the new art colours and sizes, and faster Enemies to offset the wider view.

### Rules this changes

- The view height defaults to 35 units.
- The start page and Round Summary are no longer web page elements.
- A Stage colour is shared by three Stages.

Glossary updated: Stage.

## Comments

- 2026-11-30. From "Balancing numbers": there are now 18 Stages and only six Stage colours, so say how Stages are coloured. Words run to 14 letters. Extra Enemies look like other ordinary Enemies.
- 2026-11-30. From "Settings and saved progress": settings are a playtesting tool that only a local build has, so a colour or size kept as a setting cannot be changed on the deployed page. Changes apply to a running Round at once, with no migration for changed or removed settings.
- 2026-12-01. From "HUD and Round screens": the owner wants the field zoomed out but not the HUD and menus. The prototype does it with a field pixel one whole screen-pixel step smaller (2 against 3, or 3 against 4, on a dense screen), and has no difference on some small windows (the field never goes under one CSS pixel per game pixel). Decide: the default view height in units (today's `worldHeight` is 26; one step out is about 35 to 39); whether Words 1/4 to 1/3 smaller than the HUD's text read well enough; and the Bomb range stays 5 to 26.5 units, which reaches the corners only of a 26-unit 16:9 view. A taller view also spawns Enemies farther out, so they take longer to arrive at the speeds of "Balancing numbers": say whether that is accepted or something else changes. The prototype drew the menus in pixel art too; the owner has not said whether that is wanted.
