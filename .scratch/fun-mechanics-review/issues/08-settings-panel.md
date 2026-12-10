Type: grilling
Status: resolved
Blocked by: 

# Settings panel questions

## Question

From ticket 05, still open: Escape while the panel is open (does nothing now); Menu while the panel is open (leaves the Round); whether clicking the field closes the panel; "never goes back" with the 18-Stage table; the Camera slide clamp when the view shrinks. Ticket 04: the upper ends of the widened ranges are the agent's choices (list in ticket 04 Comments); after retuning defaults with "Copy defaults file", two spec-pin tests fail until updated; 1000 Lives draws one row of squares under the Points lines. The ranges of every setting added in tickets 21 to 27 are listed in each ticket's Comments for review (ADR 0005 and 0007).

Detail: `.scratch/fun-mechanics-build/HANDOVER.md` (open items 4 to 6) and the Comments of tickets 04, 05, 21 to 27.

## Answer

1. Escape closes the panel (never leaves): [ticket 34](../../fun-mechanics-build/issues/34-escape-closes-settings-panel.md).
2. Menu while the panel is open keeps leaving the Round, no confirmation.
3. A click on the field stays inert; only the Settings button and Escape close the panel.
4. "Never goes back" holds with the 18-Stage table: a changed row applies from the next spawn; the Stage never goes back and no counted Enemy is redone. No code change.
5. Camera slide not clamped when the view shrinks: acceptable.
6. All widened ranges (ticket 04) and those of tickets 21 to 27 accepted as built.
7. Spec-pin tests failing after "Copy defaults file" stay on purpose; README note in ticket 34.
8. 1000 Lives row running under the Points lines: acceptable.
