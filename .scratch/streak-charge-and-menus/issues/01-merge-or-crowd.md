Type: prototype
Status: resolved
Blocked by: none

# Merge or crowd

## Question

Play two rough versions and react: (a) one merged meter for the Streak and the Charge, where a Typo drains it and its level sets the Bonus and the Power reach; (b) the current Charge and Streak, plus slow Enemies that crowd the Player so a high Charge is easier to reach. Which feels better to keep a streak with, and does either make Powers worth playing for? Link the prototype under prototypes/.

## Prototype

[prototypes/01-merge-or-crowd.html](../prototypes/01-merge-or-crowd.html): open it in a browser. Toggles: current Charge + Streak or one merged meter; crowd off or on; Powers off or on; pace 20, 48 or 100 wpm. Not resolved: waiting for the owner's verdict.

## Owner's feedback so far
- Crowd: yes. Add more Enemies and Mini-bosses together with the slow Enemies.
- Merge: the first idea (one meter, Typo knocks off a Level) is not enough; the owner wants more, and more creative, merge ideas. Ticket stays claimed until a merge variant is chosen.

## Answer

Prototype: [prototypes/01-merge-or-crowd.html](../prototypes/01-merge-or-crowd.html) (throwaway; its lag logic is not the rule, see below). Verdict by the owner after playing:

- **Crowd: yes, with no special Enemy kind.** All Enemies are slower and there are more of them, Mini-bosses included. The grey slow Enemies of the prototype are not wanted. How much slower and how many more goes to ticket 03.
- **Streak: just data.** The Streak no longer gives the Bonus; the Longest Streak is still tracked.
- **Merge: a hybrid, not one merged meter.** The Charge stays and the Streak is rebuilt on top of it, as the rhythm:
  - The Charge has many more steps (the prototype used 20, very slow to very fast typing). The demand per step does not rise with the Stage.
  - A hidden progress bar fills while the Player keeps typing at a step. A full bar pays a Bonus that grows with the step (+1 up to +5 in the prototype, steps grouped; 6 s per bar). Going up a step keeps the progress and the Bonus; going down a step clears the progress and keeps the Bonus; only a Typo clears the progress and the Bonus.
  - The progress is shown as a glow on the current step that brightens the longer the Player stays (no second bar: it distracted). A full bar flashes it and sends a `+N` flying from the step to a Bonus counter at the left of the Charge bar; the counter rises when the `+` arrives.
  - The Charge is drawn as a scrolling lens: a few steps shown large, the lag top at the middle mark, the steps sliding under it with easing, never jolting; the gap between the lag top and the real Charge top is drawn dimmed; a thin strip shows all steps.
- **The lag keeps today's logic** (the Sticky Fill of the fun-mechanics spec, section 11: rises with the fill, holds 1 s once the fill is below it, then slides down). The prototype's "lag is only the step" version felt different and is dropped. Not changed in the prototype.
- **Extras kept: the distance Bonus only** (an Enemy killed inside the current reach circle pays double; the exact rule goes to ticket 03). Dropped: armour, Overdrive, Streak boosting the gain, the median-interval Rhythm reward, spending the meter, and the one merged meter.
- **New idea, for ticket 04:** the stars of the background slowly change colour to show the reach of the Powers even before the Player selects a Power with a range, so the range appears gradually and never flashes.

Open for ticket 02: whether the Bonus and the Streak still carry between Rounds; the glossary terms that change.
