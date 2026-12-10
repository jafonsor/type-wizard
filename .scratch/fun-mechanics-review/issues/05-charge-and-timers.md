Type: grilling
Status: resolved
Blocked by: 

# Charge and timer rules the spec left open

## Question

1. The Charge bar, the double Points timer and the Round clock also hold in the second before a Break (`Cleared`), not only during it. The spec says "during a Break". Wanted?
2. The Charge's Sticky Fill hold and slide details are the implementer's reading of spec section 11 (hold starts when the fill first falls below the Sticky Fill; the slide is the drain plus 0.6 Levels/s eased in; a fill exactly on a quarter line drains as the lower one).
3. Timer HUD: double Points is row 0 and the snowflake row 1, fixed in place; the ×2 bar is one bar for the longer of double Points and the longest Jackpot; the snowflake is measured against 6 s, so a Freeze Power at 4 s shows two thirds. The Caps Lock line could reach row 1 in a very narrow window. Keep, or pack the rows upward?
4. Looks the spec leaves open (Charge square size and colours, Sticky Fill at 35% alpha, ring and icon colours, diamond size) are the implementers' choices.

Detail: Review notes of tickets 22, 23, 24 and 27.

## Answer

1. Yes: the Charge bar, the double Points timer and the Round clock hold from `Cleared`. Spec sections 3 and 11 now say so.
2. Kept as built; the hold start and the quarter-line rule are written into spec section 11.
3. Fixed rows kept (no repacking), recorded in spec section 16. The Caps Lock line must never reach the timer rows: follow-up [ticket 31](../../fun-mechanics-build/issues/31-caps-lock-line-clear-of-timers.md).
4. Looks accepted as built; tuning waits for the full-Round play (ticket 12).
