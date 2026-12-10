Type: grilling
Status: resolved
Blocked by: 

# Speed and spawn placement

## Question

1. Mini-boss and Boss approach speed is always capped by the Stage speed (spec section 4 formula `1.3 × 12 × chars / P`, capped). Wanted, or should they be allowed faster?
2. Bolt, Power and Comet moments stop 3, 6 and 9 spawn gaps before the end of the Waves, so the draw is not uniform over the Stage; a Bolt Enemy due at the same spawn takes it and the Power or Comet waits. Wanted?
3. Power moments and Comet kinds are drawn in shuffled sets that run on across Stages.

Detail: tickets 13, 20, 23 and 26 Review notes; code review Spec axis in the ticket 27 file.

## Answer

1. Keep the cap: Mini-bosses and Bosses are never faster than the Stage's Enemy speed. Written into spec section 4.
2. Keep as built: margins of 3, 6 and 9 spawn gaps, and a Bolt Enemy due at the same spawn takes it while the Power Enemy or Comet waits. Written into the spec's Power section.
3. Keep: shuffled sets run on across Stages.

No code change, no follow-up ticket.
