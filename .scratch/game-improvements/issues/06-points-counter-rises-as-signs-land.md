# 06: Points Counter rises as signs land

**What to build:** The HUD Points line goes up by one each time a Plus Sign reaches the Player, while the Points themselves still add up at the Kill.

**Source:** `.scratch/game-improvements/spec.md` (section 6, second half; Points Counter in the glossary)

**Blocked by:** 05 (one sign per Point, and the new flight timing)

**Status:** ready-for-agent

- [ ] Displayed Points equal the true Round Points minus the number of Plus Signs not yet finished at the frame time, counting every sign as pending from the Kill until it ends, including before the Shot arrives
- [ ] The value is computed in the Scene builder from the Kill records and the frame time, with no new state
- [ ] The Streak count, Streak Meter, Bonus label, Total line and Round Summary stay immediate
- [ ] At Round end the counter shows the true Round Points at once, even while signs are still flying
- [ ] Tests cover the counter before the Shot arrives, mid-flight, after the last sign, with several Kills overlapping, and at Round end
