Type: prototype
Status: resolved
Blocked by: none

# Look of typable words

## Question

Rough versions of the start page, Trader Outpost, Hangar and Round Summary with a few treatments for typable words (accent colour, brackets or underline, typed letters changing colour, plain text dimmed). Pick one rule for every screen, with clicks kept. Check it at narrow windows. Link the prototype under prototypes/.

## Prototype

[prototypes/06-look-of-typable-words.html](../prototypes/06-look-of-typable-words.html): four treatments (A accent+underline, B brackets with others dimmed, C key-cap chip, D prompt glyph + progress underline) over start, outpost, hangar, summary; width toggle wide/480/320. Awaiting owner reaction.

## Answer

Owner picked variant B of [the prototype](../prototypes/06-look-of-typable-words.html), one rule for every screen:

- A typable word is in square brackets, monospace, bright white; typed letters turn gold; all other text (names, effects, stats, hints) is dimmed. Clicks stay.
- The bracketed word is its own element, apart from the item's display name and from the target it acts on: a card or Enemy shows `[hull]`, then "Hull", then the effect, then the price.
- The Trader Outpost and the Hangar are a circle of Enemies around the ship, one Enemy per item, each with its word below it; the sprite floats a few pixels (about 6 px, slow sine easing, offsets out of step) along the line to the ship.
- Buying: typing the word (or clicking) explodes the Enemy, takes the price, and about 0.7 s later the Enemy returns with its new state (rank `n/max`, next price, affordable or not; an item bought once or at its last rank returns dimmed as "owned" or "maxed").
- Looks: the four Powers use the Power Enemy look (dart in a ring of the Power's colour, icon above: heart, snowflake, outward arrows, ×2); the Comet kinds use the Comet look (round head with the icon, trail pointing away from the ship; Shockwave violet, Freeze ice blue, Jackpot gold); the other items (Hull/Lives, Ward, Drag, Loot, Repair, Bomb) are supply pods with their own icon.
- An unaffordable item is a grey Enemy, its word still typable, shaking and silent when typed (settled in ticket 08: no "N more" line).
- Not checked: the 320 px width of the Hangar's 11 Enemies (to ticket 08).
