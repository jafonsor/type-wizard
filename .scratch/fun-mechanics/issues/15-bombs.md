Type: grilling
Status: resolved
Blocked by: 05

# Bombs

## Question

How do bombs work?

- How a bomb is bought: the price, how many can be held, whether it outlasts the Round.
- How the activation challenge starts and what the field does while it runs.
- The challenge: how many Words, their length, what a mistake costs, and whether its typing counts towards Streak, words per minute and Accuracy.
- How the challenge's words per minute sets the range, and whether it is relative to the Comfortable Pace.
- The glossary term.

## Answer

Agreed with the owner, 2026-11-29.

### Buying

- Sold at the Trader Outpost for Round Points. Each Bomb bought in a Round costs more than the one before.
- At most 2 are held. Unused ones end with the Round.

### Firing

- Enter, during play, while any Enemy is on the field. Any Focus ends as with tab, with no Typo.
- The Bomb Challenge starts and the field pauses: movement, spawning, the Stage's time, the Grace Period, the Charge and the timers of Powers and Comet effects all hold.
- There is no backing out: tab does nothing. Losing window focus holds the challenge and its clock.

### The Bomb Challenge

| Part | Rule |
|---|---|
| Words | 10 random lowercase Words of 3 to 8 letters, none repeated within a challenge |
| Showing | All 10 at once; each moves on to the next at its last letter, with no space (Space stays ignored) |
| Timing | From the first key to the last |
| Typo | Sets the Bomb off at once at the lowest range, even on the first key |
| Streak | Each completed Word adds 1 (Longest Streak and Streak Meter included), so a clean challenge raises the Bonus by 1 before the blast pays. A Typo clears the Streak first, so that blast pays at no Bonus |
| Points | The Words award none of their own |
| Accuracy and words per minute | Its correct letters, Typos and time spent all count |
| Not counted | Kills and the Charge |

### Range

- A circle around the Player that grows smoothly with the challenge's words per minute, taken as a share of the Comfortable Pace.
- Any completed challenge has a small minimum, which is also what a Typo gives. The maximum reaches the corners of the default view, at about 150% of the Comfortable Pace.
- While the player types, the circle is shown on the paused field, growing and shrinking to the range the speed so far would give.

### The blast

- Removes every ordinary Enemy and Comet inside the circle, on screen or not. Mini-bosses and Bosses survive, as do Enemies outside it.
- Each removed Enemy pays 1 plus the Bonus, with the Points boosts, as Plus Signs. A Bolt Enemy gives nothing, a Power Enemy no Power and a Comet no effect.
- A removed Enemy is not a Kill and adds nothing to the Streak.
- Play resumes at once.

### Accepted

A player can press Enter, type one wrong key and get the lowest-range blast with no real typing. It costs a Bomb bought at a rising price, and the Streak.

### Rejected

The field running during the challenge; a Typo wasting the Bomb; cancelling a challenge; 5 Words of 5 letters; Words of the Stage's length; Points for the challenge Words; Space as the firing key.

### Rules this changes

- Enter fires a Bomb during play.
- Words can be typed away from any Enemy, and they build the Streak.
- The field can pause in the middle of a Stage, when the player asks for it.

### Replaces from earlier tickets

- "What upgrades may do": a Typo no longer stops a Bomb, it sets it off at the lowest range, so an Enemy can be removed without a correct letter typed. A bought item can now speed up the Streak and Bonus, through the challenge's typing.

Prices, the minimum range and the shares of the Comfortable Pace are starting values for balancing.

Glossary updated: Bomb, Word, Typo, Keystroke, Points, Plus Sign, Points Counter; new: Bomb Challenge.

## Comments

- 2026-11-28, from the owner during "What upgrades may do": bombs are bought at the end of a boss with Points accumulated during the Round. Activating one takes a challenge, typing a list of Words without mistakes, and the final words per minute of the challenge sets the bomb's range.
- 2026-11-28, from "What upgrades may do": sold only in Breaks (after every Mini-boss and in a continued Round); not sold or improved by the permanent store, and not given by Power Enemies. A bombed Enemy gives Points but is not a Kill, so bombed Enemies help pay for the next bomb, which the price has to allow for. Mini-bosses and the Boss are immune.
- 2026-11-28, from "Roguelite upgrade layers" (suggestions, not decisions): limit the number held, say whether any outlast the Round, consider a rising price per Bomb within a Round, and say whether spent Points still reach Total Points.
- 2026-11-28, from "Bosses and Mini-bosses": Breaks, where Bombs are sold, follow each Tier's Boss (not Mini-bosses). Bosses and Mini-bosses carry lists of Words.
- 2026-11-28, from "Power Enemies": a typed challenge was proposed for sizing Powers and replaced by the Charge, which comes from a steady rhythm. The Bomb's own challenge is unchanged. The more Points Power doubles the Points of bombed Enemies.
- 2026-11-29. From "Upgrade stop or no stop": in the Shop, Bombs compete for Round Points with the four Upgrades and restoring a Life. Items are bought by typing their word and the Break ends on Enter. Whether spent Points count towards Total Points belongs to "Points and the store".
- 2026-11-29. From "Points and the store": the Bonus has no cap, so a very accurate player can have thousands of Points at a Break, and the number of Bombs bought or held needs its own limit if one is wanted. A Bolt Enemy removed by a Bomb gives nothing.
- 2026-11-29. From "Rewarding a steady pace": the Charge bar is frozen during a Bomb's activation challenge, neither filling nor draining.
- 2026-11-29. From "Symbol and capital Enemies": the Trader Outpost also sells Comet kinds and their ranks for Points. A bombed Comet gives Points but no effect; an Enemy under a Jackpot gives doubled Points when bombed. Case must match on all Words, so say whether challenge Words hold capitals or symbols.
- 2026-11-29, from the owner during grilling: the field pauses during the challenge, to let the player focus on it; the challenge is 10 random Words; a Typo makes the Bomb explode with the lowest range.
- 2026-11-29, from the owner during grilling, on what the challenge counts towards: "let's make the screen go boom with all the bonuses" - the challenge affects the Streak Bonus, and the Bonus affects what the bombed Enemies give.
- 2026-11-29. The owner confirmed the whole summary.
- 2026-11-30. Partly replaced by "Balancing numbers": the Bomb's range follows the Stage's pace.
