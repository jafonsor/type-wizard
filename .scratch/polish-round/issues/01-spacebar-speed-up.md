Type: prototype
Status: resolved
Blocked by: none

# Spacebar speed-up

## Question

Holding space freezes the Charge's drain and makes the Enemies move faster towards the Player, so the Player can keep a high Bonus in the early, slow Stages. The stars rush towards the centre like a speed effect. Prototype 3 or 4 rough variants of the look and feel (how fast, how the stars streak, what the Charge bar and Player show while held, any limit or cost so it is not free) and let the owner pick. Settle the numbers and the limit.

## Comments

Prototype built: `.scratch/polish-round/prototypes/01-spacebar.html` (open in a browser; keys 1-4 or `?variant=A..D`). Variants: A free warp 3x; B 2.5x with a 3 s fuel tank; C eased ramp to 5x, Rhythm paused while held; D 2x, a Typo while held costs 3 Charge Steps. Awaiting the owner's pick (and numbers/limit).

## Answer

Variant D of the prototype (`prototypes/01-spacebar.html`), changed by the owner:

- Holding space (a hold key, not a toggle) makes Enemies and stars move 2x faster towards the centre; the stars streak short, green-tinted, rushing to the centre; a ring pulses round the Player.
- The Charge freezes (no drain) and its bar looks disabled: a rectangle is drawn around it and all its colours turn to shades of gray.
- No typing while space is held: letters typed are ignored (not a Keystroke, not a Typo). This is the limit and the cost, so it replaces D's "Typo drops 3 Charge Steps".
- Releasing space returns the Enemies, stars and Charge to normal at once. No tank, no ramp, no setting for the 2x yet (the amendment may make the 2x a setting).
