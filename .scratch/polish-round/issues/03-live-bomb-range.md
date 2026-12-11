Type: grilling
Status: resolved
Blocked by: none

# Live Bomb range and Typo animation

## Question

In a Bomb Challenge the range now starts at the lowest and grows from the first letter typed, drawn like the Charge bar with a lag, through the Charge's range logic (Charge Step ladder, Sticky Fill) so nothing moves fast. A Typo animates the mistyped Word for a moment so the Player sees why it failed. Decide: what the live wpm is measured over, how the circle and bar are shown, how the lag works while the field is paused, what the Typo animation is and how long it lasts, and the glossary changes to Bomb Challenge and Typo.

## Answer

- **Live wpm:** the running average from the first key (correct characters after the first, over 5, per minute of the Challenge's own clock), as today; reads 0 until two letters are typed, so the range starts at the lowest and grows from the first letters.
- **Display:** the orange range circle on the paused field plus a Charge-style bar of 20 Steps under the Words (bright fill = live range, paler Sticky Fill = lagged range), with the live wpm as a number replacing the "words per minute" line. Circle and bar show the lagged value.
- **Step ladder:** the range snaps to the 20 Charge Steps (Step 1 = radius 5, Step 20 = 26.5). The drawn circle radius and bar do not hop: they ease continuously towards the current Step's radius (rising and falling, no overshoot), so nothing jitters or jumps. The Sticky Fill's hold and slide still lag a fall.
- **Blast:** uses the Step radius of the lagged value as it stands at the last key; the blast ring starts from the radius drawn at that moment.
- **Clock:** the Sticky Fill hold, slide and the drawn ease run on the Challenge's own clock (from the first key; held while the window is away; nothing moves before the first key).
- **Typo animation:** only in a Bomb Challenge. The mistyped Word shakes and flashes red for 0.6 s (fixed, not a setting), the expected letter shows red with the wrong key shown briefly, the circle and bar ease to the lowest range, then the blast fires at the lowest range. Keys are ignored and the field stays paused during the beat. The Streak, Rhythm and Bonus clear at the key, not at the end. The Focused-Word Typo (Lock) is unchanged.
- **Glossary:** Bomb Challenge and Typo entries edited (done).
