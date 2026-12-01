Type: research
Status: resolved
Blocked by:

# Typing trainers and consistency

## Question

How do existing typing tools train speed and consistency, and what is known to work?

1. How do tools such as Monkeytype, keybr and others define and measure consistency or steady pace (the formula, the time window, whether spaces and errors count)?
2. How do they show and reward a target pace during typing (pace caret, minimum-speed modes, live wpm)?
3. How do they find a player's weak keys or letter pairs, and how do they choose practice text from that?
4. What does primary research say about practice that improves typing speed and accuracy (pacing, accuracy-first, targeted practice)?

Feeds "Rewarding a steady pace" and "Weak-key training". Findings: `.scratch/fun-mechanics/research/01-typing-trainers.md`.

## Answer

Full findings: [research/01-typing-trainers.md](../research/01-typing-trainers.md). Tool behaviour comes from source and docs, not from running the tools.

- Consistency has no shared definition. Monkeytype scores the variation of per-second raw wpm from 0 to 100, counting spaces and wrong letters; Klavaro uses correct keystrokes only; Amphetype includes correction time. None was found in keybr.
- Pace: Monkeytype has a constant-speed pace caret, live wpm and fail-below floors, off by default. keybr uses a per-letter target speed to colour and unlock letters. No examined tool pays a bonus for holding a pace.
- Weak keys: keybr ranks single letters by time and puts the weakest in every word. Monkeytype `weakspot` adds an error penalty. Amphetype also drills trigrams and words. No examined tool chooses text from weak letter pairs.
- Research is old, correlational or small. One 1968 classroom experiment found no gain from external pacing; a typewriter-era synthesis opposes metronomic drills and favours goals slightly above the current rate, with speed and accuracy practised apart. Short spaced sessions beat long ones.
- No controlled study was found showing that pace carets, consistency rewards or adaptive weak-key practice work.
