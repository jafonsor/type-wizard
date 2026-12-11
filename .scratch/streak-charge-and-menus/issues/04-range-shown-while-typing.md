Type: grilling
Status: resolved
Blocked by: 03

# Range shown while typing

## Question

Rules for drawing a Power Enemy's or Comet's range only while its Word is typed: when it appears, how it changes with the range steps, what a Typo or Lock does to it, how a Mini-boss or Boss list is treated, how it avoids clutter, and how the Player tells which Enemy carries the effect before typing it.

## Added by ticket 01 (owner's idea)
The stars of the background slowly change colour to show the range of the Powers (the reach for the current Charge step) even before the Player selects a Power Enemy with a range, so the transition to the drawn range is smooth and nothing flashes. Settle: what the colour maps to, how slow, what it does with no Power Enemy alive, and how it hands over to the drawn circle.

## Answer

Decided with the owner (yes to all seven).

- **When:** from the first correct letter of a Power Enemy's or Comet's Word (its Focus) until the Kill, a Typo, a Tab or a Lock. Nothing is drawn before the first letter, apart from the star colour.
- **What and where:** freeze, push back and double Points: one circle around the Player, radius = the current reach (follows the Charge Step through the Sticky Fill). Comets: one circle around the Comet, moving with it, radius = the reach at the Charge Step. Restore a Life: no circle; its icon pulses and the empty Life slot glows while it is Focused. The circle resizes smoothly; nothing flashes. Replaces section 12's "all four reaches faintly" rings and section 13's "no range is drawn before the Kill".
- **Typo, Tab, Lock, death:** a Typo or Tab fades the circle out in about 0.3 s (not red; red stays for the Word). A Lock fades it out and it returns when the Focus does. A Kill turns it into the existing ring burst. A Hit keeps it (the Power survives a Hit). A new Focus moves it.
- **Mini-bosses and Bosses:** Power Enemies and Comets are never Mini-bosses or Bosses, so no list carries a range; nothing to draw.
- **Clutter:** at most one circle, for the Focused Enemy: a thin ring of squares with a faint tint inside, drawn under Enemies and Words, never clipped at the screen edge.
- **Which Enemy carries an effect:** each Power keeps its own icon and ring colour, Comets their icons. New: the Focused Enemy gets a thin line to the Player and its Word at full brightness; other Enemies' Words dim to about 70% while typing.
- **Star colour:** the stars slowly shift hue with the reach of the current Charge Step (cool blue low, warm gold/white high), easing over about 2 s, subtle, never flickering. Off until the first Power is bought (with the Charge bar). It follows the Charge Step even with no Power Enemy alive. The drawn circle takes the same hue.
- **Spec sections touched:** 12 and 13 (reach drawing), 16 (HUD), 17 (settings: fade times, dim level), plus the art/colour section for the stars.
