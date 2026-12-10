**Status:** ready-for-agent
**Blocked by:** none

# Exclude the offensive-looking Words of 9 to 14 letters

From the review ticket "Start-up delay, word list and the CI" (`.scratch/fun-mechanics-review/issues/09-performance-and-words.md`). The selection is in ticket 03's Comments, "Offensive-looking words of 9 to 14 letters".

## What to build

- Add to `exclude.txt` and regenerate `words.txt` with `tools/make-words.sh`: the sexual, bodily or medical, insult and violent groups of that list, and the other forms of already-excluded words (`bloodying damnation damnedest ejaculations incestuous pornographic escorting snatching suckering`).
- Keep the neutral words about sex or identity (`homosexual`, `heterosexual`, `hermaphrodite`, ...).
- Search the whole list for stems of the excluded words, not only the selection.

## Acceptance criteria

- [ ] None of the excluded words is in `words.txt`; the neutral identity words still are.
- [ ] `check-words.sh` passes and running the script twice gives the same file.
- [ ] Every Stage still has enough Words for its spawns; tests that pin the word count say the new number.
