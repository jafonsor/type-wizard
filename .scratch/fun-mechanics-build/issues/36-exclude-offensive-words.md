**Status:** done
**Blocked by:** none

# Exclude the offensive-looking Words of 9 to 14 letters

From the review ticket "Start-up delay, word list and the CI" (`.scratch/fun-mechanics-review/issues/09-performance-and-words.md`). The selection is in ticket 03's Comments, "Offensive-looking words of 9 to 14 letters".

## What to build

- Add to `exclude.txt` and regenerate `words.txt` with `tools/make-words.sh`: the sexual, bodily or medical, insult and violent groups of that list, and the other forms of already-excluded words (`bloodying damnation damnedest ejaculations incestuous pornographic escorting snatching suckering`).
- Keep the neutral words about sex or identity (`homosexual`, `heterosexual`, `hermaphrodite`, ...).
- Search the whole list for stems of the excluded words, not only the selection.

## Acceptance criteria

- [x] None of the excluded words is in `words.txt`; the neutral identity words still are.
- [x] `check-words.sh` passes and running the script twice gives the same file.
- [x] Every Stage still has enough Words for its spawns; tests that pin the word count say the new number.

## Comments

120 words added to `exclude.txt`: the whole selection of ticket 03 plus other forms found by searching the whole list for stems (`behead beheads beheaded molest molests molested cretin cretins imbecile jackass vulgar vulgarer obscene obscener genocide genital castrate copulate defecate foreskin testicle strangle damned bloodied bloodier bloodies blooding bloodiest`; some are shorter than 9 letters). Not excluded, for the owner: other stems found but not in the selection (`sluts whores bastards bitched bitching rapists raped penises vaginal anuses rectums`). `words.txt` is 38,232 Words (was 38,352); every length keeps 313 or more. `tools/check-words.sh` now also checks a sample of the new exclusions absent and the neutral words present. `make-words.sh` run twice gives the same file. No test pins the word count.

Closing commit: 09275ed Exclude the offensive-looking Words of 9 to 14 letters
