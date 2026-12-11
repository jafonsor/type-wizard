# Polish round: amendment to the streak-charge-and-menus spec

**Status:** ready to slice into implementation tickets (assembled from the map's five tickets and its decided notes, see [map.md](map.md); sliced in [../polish-round-build/issues/](../polish-round-build/issues/))

This amends [the streak-charge-and-menus spec](../streak-charge-and-menus/spec.md) and, through it, [the fun-mechanics spec](../fun-mechanics/spec.md). Where they disagree, this amendment wins. Vocabulary is in [GLOSSARY.md](../../GLOSSARY.md), with the edits in section C. The tickets in [issues/](issues/) hold the reasons; the prototypes in [prototypes/](prototypes/) are throwaway references (`01-spacebar.html` variant D, `02-counter.html` variant E).

Owner's list (2026-12-11): ten small improvements to the Outpost, Hangar, Bomb Challenge, Charge bar and multi-word Enemies, plus a new spacebar key.

**Out of scope:** new Powers, new Comet kinds, new Stages or Enemy shapes.

## A. Rules that change

### A1. Locked items at the Outpost (streak-charge-and-menus A7, A9)

- Every Power kind and Comet kind the Player has **not yet unlocked in the Hangar** shows at the Trader Outpost as one more item, in the dim locked look, after all the buyable and unavailable items. Its label in place of the price is `Unlock in Hangar`.
- Its look follows A8: the Power Enemy look for a Power, the Comet look for a Comet kind, the bracketed word dimmed with the rest. The Words are the Outpost's extra-Power-Enemy words (`heals`, `chills`, `pushes`, `doubles`) for the four Powers; a Comet kind, which the Outpost does not sell, takes its Hangar word if no other word on the screen starts with the same character, otherwise the shortest variant that does not clash (A8's rule); the implementer records the choice in the ticket.
- Typing a locked word plays the unaffordable shake (A9: about 0.3 s, no Shot, no Typo, no sound; the word resets). Nothing can be bought from it. It is the same look as the muted Enemy but the price line reads `Unlock in Hangar`.
- A kind that is owned but switched off is not locked: it keeps A7's rule (no card).
- Layout: a kind is either locked or has an extra-Power-Enemy card, never both, so the ring holds at most the nine items plus 7 kinds (16). It still shrinks as one and keeps clear of the ship, the HUD and the Charge bar.

### A2. No squares around the icons (A8)

- On the Outpost and in the Hangar, the square drawn around each item's icon goes. The icon, the bracketed word, the text and the price stay, and nothing is drawn around the icon. The floating sprite, the explode-and-return, the muted and dimmed looks and the shake are unchanged.

### A3. Charge bar (A11)

- **Glow:** the Rhythm glow on the current Step is stronger than today (brighter, wider fall-off) and is **clipped to that Step's own cell**: no part of it, nor of the full-Rhythm flash, is drawn over a neighbouring Step. The screenshot that prompted this shows a frame overflowing into the next Step.
- **Transparent over Enemies:** when any Enemy body or Word is drawn behind the Charge bar's rectangle, the whole bar (lens, strip, glow, Bonus counter, Streak line, and the gray look of a held Space) fades to `chargeBehindOpacity` (setting, default 35%); when none is, it is fully opaque. The fade eases over about 0.2 s (`chargeFade`, setting) so it never flickers. It never changes what the bar shows, only how much of it is drawn.

### A4. Mini-boss and Boss lists (fun-mechanics section 15, "Mini-bosses and Bosses")

- **Draw Order:** the Words of a list that are not the top (active) Word are drawn **below everything else**: below Enemy bodies and below every other Word, the top Words of lists included. (Replaces "a list's Words and squares are ordered by their Enemy's distance" for these Words; the top Word keeps its ordering, and "bodies below all Words" now has this one exception.)
- **Hidden until the top Word shows:** the Words below the top one, with their 45% opacity, are not drawn at all until the top Word is Visible (glossary). Once it is, they appear (the squares for hidden Words are unchanged). This matters when the Enemy enters from the top of the screen, where the lower Words used to show first. The "accepted: show lower Words before its top Word is Visible" line goes.

### A5. Points and Bolts counter (ticket Points and Bolts counter)

On the Outpost (Points) and in the Hangar (Bolts) the current amount is the **Watermark**: a huge number drawn behind the Player's ship, centred on it.

- Drawn behind everything (icons, words, texts, prices, the ship), faint (gold at about 9% opacity, `counterOpacity` setting), never part of typing. Its size follows the window width (`clamp(120px, 32vw, 420px)` in the prototype), so it stays behind the ship at narrow windows.
- A small gold word, `Points` or `Bolts`, sits under the ship's centre.
- It shows the live amount and changes on a purchase, no animation required.
- It **replaces** the Outpost's small Points line and the Hangar's Bolts text. The in-Round Points Counter (HUD) is unchanged.

### A6. Spacebar speed-up (tickets Spacebar speed-up, Spacebar edge cases)

New key. Holding **Space** (a hold key, not a toggle):

- Makes Enemies and stars move **`spaceSpeedFactor`** (setting, default 2, range 1 to 10) times faster towards the centre. The stars streak short and green-tinted, rushing to the centre; a ring pulses round the Player. Enemy speed here means position change only: Stage pace, spawn timing and the Wave and Stage clocks are not sped up.
- Freezes the Charge's drain, and the bar looks disabled: a rectangle is drawn around it and all its colours turn to shades of gray (the Sticky Fill's hold and slide freeze with it).
- The **Rhythm Bonus clock stops** while held (no fill, no gap timeout).
- **Typing is ignored** while Space is held: a letter is not a Keystroke and not a Typo, and cannot start, advance or drop a Focus. This is the cost; there is no tank, ramp or Charge Step penalty.
- Releasing Space returns Enemies, stars and Charge to normal at once.
- A **Focus is kept**: releasing resumes the same partly typed Word; only Tab drops a Focus. The Focus circle stays drawn and the Enemy moves at the sped-up rate.
- **Only while the field is live.** In a Bomb Challenge, a Break (and the second before it), the Outpost, the Hangar, menus and the Round Summary, Space is inert: no freeze, no streaks, no gray bar, and typing works as usual. Space was never a typable character, so nothing else changes.
- No in-game hint (Tab has none either); document it in the README only.

### A7. Live Bomb range and Typo animation (ticket Live Bomb range and Typo animation)

- **Live wpm:** the running average from the first key (correct characters after the first, over 5, per minute of the Challenge's own clock); reads 0 until two letters are typed, so the range starts at the lowest and grows from the first letters.
- **Display:** the orange range circle on the paused field plus a Charge-style bar of 20 Steps under the Words (bright fill = live range, paler Sticky Fill = lagged range), with the live wpm as a number replacing the "words per minute" line. Circle and bar show the lagged value.
- **Step ladder:** the range snaps to the 20 Charge Steps (Step 1 = radius 5, Step 20 = 26.5), through the Charge's own range logic (Step ladder, Sticky Fill). The drawn circle radius and bar ease continuously towards the current Step's radius (rising and falling, no overshoot), so nothing jumps. The Sticky Fill's hold and slide still lag a fall.
- **Blast:** uses the Step radius of the lagged value as it stands at the last key; the blast ring starts from the radius drawn at that moment.
- **Clock:** the Sticky Fill hold, slide and the drawn ease run on the Challenge's own clock (from the first key, held while the window is away, nothing moves before the first key).
- **Typo animation (Bomb Challenge only):** the mistyped Word shakes and flashes red for **0.6 s** (fixed, not a setting); the expected letter shows red with the wrong key shown briefly; the circle and bar ease to the lowest range; then the blast fires at the lowest range. Keys are ignored and the field stays paused during the beat. The Streak, Rhythm and Bonus clear at the key, not at the end. The Focused-Word Typo (Lock) is unchanged.

## B. Settings

**New:** `spaceSpeedFactor` (default 2, 1 to 10: how many times faster Enemies and stars move while Space is held), `chargeBehindOpacity` (default 35%, 0 to 100: how much of the Charge bar shows over Enemies), `chargeFade` (default 0.2 s, 0 to 5: the fade time), `counterOpacity` (default 9%, 0 to 100: the Points and Bolts Watermark).

**Fixed, not settings:** the Typo animation's 0.6 s; the Watermark's size rule; the Space key itself.

Every new setting gets a range and a one-sentence description (ADR 0005).

## C. Glossary edits

(The working tree already has the Bomb Challenge and Typo edits; keep them.)

- Add **Speed-up**: holding Space, which freezes the Charge, stops the Rhythm Bonus clock, ignores typing and moves Enemies and stars faster. _Avoid_: Warp, fast-forward, pause.
- **Charge**: the bar goes transparent over Enemies and gray during a Speed-up.
- **Outpost** (Trader Outpost): shows locked Power and Comet kinds with `Unlock in Hangar`.
- **Points** and **Bolts**: shown at the Outpost and Hangar as a Watermark behind the ship.
- **Mini-boss** and **Boss**: the Words below the top are hidden until the top Word is Visible and are drawn below everything.

## D. Slices

Tickets in [../polish-round-build/issues/](../polish-round-build/issues/), brief: [../streak-charge-and-menus-build/common-brief.md](../streak-charge-and-menus-build/common-brief.md) (overlap, test-first, gates).

1. Outpost: locked items (A1).
2. Outpost and Hangar: no squares, Watermark counter (A2, A5).
3. Charge bar: glow clipped, transparent over Enemies (A3).
4. Mini-boss and Boss lists: draw order and reveal (A4).
5. Spacebar speed-up (A6, `spaceSpeedFactor`).
6. Live Bomb range (A7, first part).
7. Bomb Challenge Typo animation (A7, second part), blocked by 6.
8. Settings, README and glossary (B, C), blocked by 1 to 7.

Tickets 3 and 5 both touch the Charge bar's look: 5 goes after 3.

## E. Open points for the owner

- A1's Comet-kind words: the Outpost does not sell Comets, so their locked cards are only a hint. If that is unwanted, drop Comet kinds from A1 (the map's note said both).
- The numbers 35%, 0.2 s and 9% are first guesses for playtest.
