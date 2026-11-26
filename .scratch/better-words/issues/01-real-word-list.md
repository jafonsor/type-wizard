# 01: Replace the placeholder with a real word list

**What to build:** Every Word on screen is a real English word. A script in the repo produces the list from SCOWL and the filters, and the result is committed.

**Source:** `.scratch/better-words/spec.md` (section 1)

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] `tools/make-words.sh` writes `frontend/words/words.txt` from SCOWL v2 size 35, US spelling, abbreviations excluded
- [ ] The upstream inputs are pinned to exact revisions, and running the script twice gives the same file
- [ ] Every line matches `[a-z]{3,8}`, the file is sorted by length, and no word repeats
- [ ] SCOWL `offensive-*` and `vulgar-*` words, the LDNOOBW English list, the project exclude file (committed, starting with `god`, `hell`, `damn`, `crap`, `balls`, `bloody`) and Roman numerals are absent
- [ ] No proper nouns: capitalised entries are dropped, not lowercased
- [ ] SCOWL's `Copyright` text is committed beside the list, and `SOURCES.md` describes the sources, revisions, filters and the LDNOOBW credit, with no placeholder wording
- [ ] The README no longer calls the list a placeholder
- [ ] The game build needs no network, and `common-test` and `renderer-test` pass
- [ ] The word count per length 3 to 8 and the wasm size change are recorded under Comments
- [ ] Verified in a real browser: the Start page's `Words: N` equals the file's line count, and spawned Words are lines of the file
