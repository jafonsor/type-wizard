# A fixed view, with pixel edges blended

Pixel art is usually drawn with each game pixel covering a whole number of screen pixels, but then the view changes with the window: about 30 to 44 units across common screens for a 36-unit target, and spawn distance, Visible Words, approach time and the Bomb's reach change with it. Instead every screen shows the same number of units from top to bottom, a game pixel may cover a fractional number of screen pixels, and its edges are blended over one screen pixel so that pixels look even.

## Considered Options

- **Whole screen pixels:** perfectly crisp, but the game plays differently on different screens. It is the fallback if blended text proves too soft.
- **Fixed view without blending:** pixels of uneven size.
- **Fixed view with blended edges (chosen).**

## Consequences

- Art is slightly soft where a game pixel covers few screen pixels, mostly on 1x screens.
- Everything shrinks with the window, with no minimum size.
- The HUD and menus use the same method with a larger pixel of their own.
