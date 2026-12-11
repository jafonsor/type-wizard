Type: grilling
Status: resolved
Blocked by: none

# Continue and the end-of-Round screens

## Question

The Round Summary and the winning screen offer only `continue`, leading to the start page, with Enter no longer replaying. Settle the flow: what the start page offers (`play`, `hangar`), whether Escape and clicks still work, what the winning screen shows before the summary, and which glossary and spec lines change.

## Answer

Owner's decisions (the Trader Outpost already works as wanted, so nothing changes there):

- Between Stages 1 to 17 the Trader Outpost opens 1 s after the field is clear and `next` starts the next Stage; no stats screen is involved. Unchanged.
- The Hangar stays reached only from the start page (`hangar`). The Round Summary no longer has `hangar`, `again` or `start`.
- The winning screen is removed. After the Stage 18 Boss's Kill (1 s later, as before) the Round Summary opens directly; it says "Round won" and shows the ring of 18 darts in the Stage colours, in place of the "how it ended" line's usual text.
- The Round Summary (after a death or a win) has one word, `continue`, leading to the start page. Escape does the same as `continue`; clicking the word stays. Enter does nothing.
- The start page keeps `play`, `hangar`, `settings` (local build); Escape does nothing there.
- Round Summary contents: the Stages passed in a line, how it ended, the Furthest Stage, Points, Bolts earned, words per minute, Accuracy, Kills, Longest Streak, active Upgrades with Hangar and Outpost ranks. The current "Streak" line goes (the Streak is data only, ticket 02).

Lines that change in the amendment: spec section 3 item 4 (winning screen opens, becomes Round Summary opens); section 13 Escape line and the Screens table (Winning row removed; Round Summary words `continue` only); section 2's "Enter plays again" row (Enter does nothing on any menu); section 14 module row 5 and the "1 s before a Break or winning screen" fixed value (1 s before a Break or the Round Summary after a win); glossary entries Round Summary (drop "after the winning screen", drop the current Streak) and Phase (Over: the Round Summary is shown, with no screen of its own for a won Round).
