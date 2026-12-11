Type: grilling
Status: resolved
Blocked by: 02

# Range steps and Stage difficulty

## Question

The Charge gets more range steps, and the demand per step does not rise in later Stages. How many steps, how the Stage paces make a larger area need faster typing, and how early Stages (Stage 1 above all) pass with no Power or with a low range. Which of today's Charge numbers (drain, Level size, radii) are replaced?

## Answer

Decided with the owner.

- **Steps:** 20 Charge Steps; an empty bar is step 1.
- **Fixed, not scaled by Stage:** a Charge Step holds 8 letters in every Stage. Holding step k needs a steady typing speed `T_k = 20 + 9.47 × (k−1)` wpm (step 1: 20 wpm, step 20: 200 wpm); the drain at step k is `T_k / 12` letters per second. Replaced: "Level size 0.3 × pace" and the four drain factors 0.4, 0.65, 0.9, 1.15. New settings: step size, base speed, speed per step. Sticky Fill hold 1 s and its slide stay (slide rate in Steps per second to be scaled by the implementer so it feels as today).
- **Reach:** the ends do not change: Powers 4 to 12.5 and Comets 3 to 7.5 units, in 20 even steps (Power +0.45, Comet +0.24 per step). More steps, same maximums.
- **Stage difficulty:** no special crowd kind. All 18 Stages get Enemy speed × 0.6 and pace × 1.25 (more Enemies, slower), table shape unchanged; the final numbers are for playtest. Stage 1 (about 25 wpm) sits at steps 1 to 2 and is clearable with no Power. Mid Stages reach the middle steps; the top steps need a burst or real speed. Later Stages need faster typing for a bigger area because the speeds are fixed.
- **Distance Bonus dropped** (replaces that line of ticket 02). Instead the double Points Power is bounded by the reach circle: while its timer runs, only Enemies killed inside the current reach circle (Power reach at the Charge Step) have their Points, Bonus included, doubled; Enemies outside pay as normal. Timer 4 to 12 s, in 20 even steps by the Charge Step at the Kill. (Owner said "increases the bonus to enemies inside the circle": read as the Points of those kills, Bonus included; correct if only the Bonus part should double.)
- **Stars' colour** shows the current reach without flicker (slow fades): goes to ticket 04.
- **Spec sections touched:** 4 (table multipliers), 7 (Points: no distance Bonus), 11 (Charge), 12 and 13 (reaches), 17 (settings).
