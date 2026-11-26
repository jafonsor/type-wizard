# 02: One Word per start letter, then repeat the closest

**What to build:** A new Enemy's Word starts with a letter no other Word on screen starts with. When there is none, it repeats the letter of the closest Enemy whose letter is not already repeated. No letter ever starts more than two Words on screen.

**Source:** `.scratch/better-words/spec.md` (section 2; Available Letter and Repeated Letter in the glossary)

**Blocked by:** 01

**Status:** ready-for-agent

- [ ] While some Available Letter has a Word of the Tier's length, the spawned Word starts with an Available Letter, chosen by taking the next such Word in the Tier's bag
- [ ] Otherwise it takes the letter of the closest Enemy among those whose letter starts exactly one Word on screen (distance at the spawn; a tie goes to the earlier spawn)
- [ ] A letter with no Word of the Tier's length off screen is skipped, and the next closest Enemy's letter is tried
- [ ] The rule counts Words of every Tier on screen
- [ ] No letter starts more than two Words on screen, and no two Words on screen are equal
- [ ] After a Kill, a Repeated Letter can be repeated again; a letter with no Word left on screen is available again
- [ ] Words passed over stay in the bag in order; the bag is reshuffled only when its queue has no eligible Word and the Tier's list does
- [ ] When nothing can spawn, one spawn is owed at most: it happens on the first Tick a Word can be drawn, the next a full interval later, and Tier counters do not move meanwhile
- [ ] The `wordLookahead` setting is gone from the code, the Settings page and the README; a saved record that holds it still loads
- [ ] A seed still gives a fixed sequence of Words
- [ ] `WordsTests` and `StateTests` cover each rule above; the lookahead tests are replaced, and other tests whose tiny word lists have too few start letters for their Enemy count get longer lists
- [ ] The module comment of `Game.Words` and the README describe the new rule
- [ ] Verified in a real browser with a fast spawn seed: first letters stay distinct until the letters run out, then repeat nearest first
