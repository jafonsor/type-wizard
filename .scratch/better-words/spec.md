# Better Words: spec

Decided on 2026-11-26, after the author played the game: the Words are unrecognisable, and two Words on screen too often start with the same letter. Vocabulary is in `GLOSSARY.md` (Available Letter and Repeated Letter are new). Where this spec disagrees with `.scratch/type-wizard/spec.md` (section 10 and the `wordLookahead` setting), this one wins.

## 1. A real word list

The cause of the gibberish: `frontend/words/words.txt` is still the placeholder of 400 made-up strings. The list decided in `.scratch/type-wizard/issues/10-dictionary-pipeline.md` was never built. Build it.

- **Source:** SCOWL v2 (`en-wl/wordlist`, branch `v2`), size 35, US spelling, abbreviations excluded.
- **Filtering:** keep `[a-z]{3,8}`. Remove words SCOWL tags `offensive-*` or `vulgar-*`, the LDNOOBW English list, a project-owned exclude file (starting with `god`, `hell`, `damn`, `crap`, `balls`, `bloody`), and Roman numerals (`xci`, `xcix` and the like).
- **No frequency filter.** Odd real words are acceptable (decided; a list cut to frequent words was offered and declined).
- **Pipeline:** an offline script, `tools/make-words.sh`, writes the committed `words.txt` (one word per line, sorted by length). SCOWL's `Copyright` text and a rewritten `SOURCES.md` sit beside it, with credit for LDNOOBW (CC BY 4.0). The game build needs no network.
- **Embedding:** unchanged (`file-embed`, the three rules in `Frontend.Words`).

Research, including licences and approximate counts: `.scratch/type-wizard/research/03-word-list-source.md`.

## 2. Start letters

A start letter is the first letter of a Word. The rule covers all Words on screen, of every Tier. It replaces the first-letter lookahead.

On each spawn, the new Enemy's Word has the current Tier's length and is chosen like this:

1. **Available Letters.** Take the next Word in the Tier's shuffled bag that starts with any Available Letter. This picks letter and Word in one step, so a letter with more Words comes up more often.
2. **Otherwise, repeat a letter.** Among the letters that start exactly one Word on screen, take the letter of the Enemy closest to the Player, measured at the moment of the spawn (a tie goes to the earlier spawn, as for Focus). Take the next Word in the bag with that letter.
3. A letter with no Word of the Tier's length that is not already on screen is skipped: in step 2, the next closest Enemy's letter is tried. Step 2 also applies when Available Letters exist but none of them has such a Word.
4. **Limit.** A letter never starts more than two Words on screen. If no letter can be used, nothing spawns.

**Release.** A Word leaves the screen at its Kill. When one of the two Words of a Repeated Letter leaves, the letter is no longer repeated and may be repeated again. It becomes available when no Word on screen starts with it. All of this follows from the Words on screen, so no separate record of letters is needed.

**The bag.** There is still one shuffled bag per Tier. Words the rule passes over stay in it, in order. When the queue holds no Word for the letters being tried but the Tier's list does, the bag is reshuffled as today, with the recent draws moved to the back (best effort).

**Resuming.** While nothing can spawn, at most one spawn is owed. It happens as soon as a Word can be drawn, and the next one follows a full spawn interval later. Missed spawns are not released in a burst. Tier counters advance only on real spawns.

With the real list hardly any Word starts with "x", so the limit is about 50 Enemies on screen. The Player is expected to die long before that.

**Setting removed.** `wordLookahead` ("Word lookahead") goes, with its field and range. A saved settings record that still holds it loads, ignoring the key; the settings version does not change.

## Unchanged

No two equal Words on screen. The closest Enemy wins when a key matches several Words. Selection is deterministic for a seed, and the word list is a parameter of `step`. How Words are drawn does not change.

## Out of scope

Frequency weighting, non-English or custom word lists, changes to spawn timing or Tier size.
