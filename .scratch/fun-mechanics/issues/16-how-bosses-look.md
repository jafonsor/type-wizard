Type: prototype
Status: resolved
Blocked by: 06, 17

# How Mini-bosses and Bosses look

## Question

How do a Mini-boss and a Boss appear on screen?

- Where the list of up to 3 Words sits, how the top Word stands out from the ones to read ahead, and how it fits Draw Order.
- Whether the player sees how many Words remain, and how.
- The diamond and hexagon with their inner shapes: sizes and colours.
- What the Camera, the Cursor, spawning outside the slide window and the pushback need so the bigger shape and its list stay readable.

## Answer

Agreed with the owner, 2026-11-30: the [prototype](../prototypes/16-bosses/index.html) as it opens (layout A, Stack, with every button at its starting value). Sizes are in world units, for the game view of "Space theme".

### The Word list

- Up to 3 Words stacked under the hull, whatever side of the Player it is on, with no flip. The top Word is nearest the hull, where an ordinary Word sits; the two below it are the same size at 45% opacity. Typed and Lock colours show on the top Word only.
- The top Word is centred 0.72 below the hull's lower edge, and the lines are about 1.1 apart.
- Under the third Word, one small square in the Stage's colour for each hidden Word.
- Draw Order: every Word of the list, and the squares, are ordered by the Enemy's distance, like any Word. Bodies stay below all Words.

### Hulls and progress

| | Mini-boss | Boss |
|---|---|---|
| Hull | Diamond with a point on each side | Hexagon, pointed left and right |
| Width x height | 2.3 x 1.6 (1.5 times a dart's width) | 3.9 x 3.4 (2.5 times) |
| Inner shape | A diamond core | A hexagon ring around a hexagon core |

- The outline is in the Stage's colour, cut into one plate per Word of the whole list. Each typed Word dims its plate, which stays in place.
- The inner shapes are the Stage's colour mixed half with white. The core shrinks as Words are typed, and the Boss's ring fades with it.
- The Boss's core fades in and out about every 3 seconds. Hulls do not turn.

### Cursor, Camera, spawning and pushback

- The Cursor's brackets go around the hull, not the top Word, and grow with it.
- The Camera brings only the top Word into view.
- A Mini-boss or Boss spawns with its hull and top Word outside the slide window.
- The pushback is as in "Bosses and Mini-bosses": about halfway back to the screen edge.

### Accepted with these

- A Boss approaching from above covers the Player with its list from about 6 units away.
- A Boss spawning above can show its third Word and squares on screen before its top Word is Visible.
- The Camera may leave lower Words of a list off screen at the bottom edge.

### Rejected

The list trailing away from the Player (B), the list on one line with a bar above the hull (C), flipping the stack above the hull, a "+7" count, plates that break off, the larger hull sizes, and the Cursor around the top Word.

### Rules this changes

- An Enemy's body can be bigger than an ordinary Enemy's, and the Cursor and spawn distance follow its size.
- A spawning Enemy's read-ahead Words need not be outside the slide window.

Glossary updated: Camera. The Caps Lock warning belongs to "HUD and Round screens"; the contact distance of the new shapes went to "Balancing numbers".

## Comments

- 2026-11-28, from "Power Enemies": design the Power Enemy mark here too: an ordinary square in the Tier's colour with a symbol for each of the four Powers (restore a Life, freeze, push back, more Points) and a pulsing outline, distinct from the Mini-boss diamond and Boss hexagon. The mark disappears on a Typo.
- 2026-11-29. From "Symbol and capital Enemies": every Word of a Mini-boss or Boss starts with a capital, and the game warns when Caps Lock is on.
- 2026-11-30, from the owner during "Space theme": Bosses have more Words than are visible, so they need a visible cue to progress: first something on the Word list hinting at hidden Words, and boss looks that change with progress. First try in the [Space theme prototype](../prototypes/17-space-theme/index.html), look D, not yet judged: one small square under the list per hidden Word; a hull with one plate per Word that dims as its Word is typed, with a shrinking core.
- 2026-11-30. "Space theme" is resolved: the diamond and hexagon stay, drawn as pixel hulls, and the Power Enemy mark is settled there (ring and icon above a dart), so it is no longer a question here. The owner has not said whether the progress cues above are right; confirm them.
- 2026-11-30. Prototype ready for the owner: [three list layouts](../prototypes/16-bosses/index.html) (A Stack: under the hull; B Tow: top Word under the hull, the rest trailing away from the Player; C Line: side by side), with buttons for hull sizes, inner shape, hidden-Word and hull progress cues, Draw Order, Cursor, Camera and spawn. Rebuild with `python3 build.py`.
- 2026-11-30. Found while building: one pixel size means read-ahead Words cannot be smaller, only dimmer, framed or placed apart. With a Stage 3 Boss at "1.5× / 2.5×": in A the list covers the Player when the Boss is above and closer than about 6 units; keeping the whole list outside the slide window at spawn moves only an A Boss from above further out (17.3 to 19.9 units); an 18-Word Boss makes B's trail run off screen.
- 2026-11-30. The Caps Lock warning belongs to "HUD and Round screens". Waiting for the owner's verdict.
- 2026-11-30, the owner on the prototype: "I like the defaults".
