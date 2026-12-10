Type: grilling
Status: resolved
Blocked by: 

# Start-up delay, word list and the CI

## Question

1. First Enemy appears about 0.54 s later on a fresh page load with the 14-letter list (median 844 to 1,381 ms). `.scratch/first-enemy-delay/issues/01` is still needed.
2. Offensive-looking words remain in the word list (ticket 03).
3. A Tick is sometimes applied only at the next wasm call when requestAnimationFrame is stepped by hand (old and new builds).
4. The forced rebuild of wasm `common` stalled once (not reproduced). CI has never run on this branch: push, Pages and the workflow are the owner's.

Detail: `.scratch/fun-mechanics-build/HANDOVER.md` open items 1 to 5.

## Answer

1. First Enemy delay: build the word sets at app start: [ticket 35](../../fun-mechanics-build/issues/35-word-sets-at-app-start.md), target within 100 ms of a later Round.
2. Offensive-looking words: exclude the sexual, bodily or medical, insult and violent groups and other forms of listed words; keep the neutral identity words: [ticket 36](../../fun-mechanics-build/issues/36-exclude-offensive-words.md).
3. The late Tick under a hand-stepped requestAnimationFrame: ignored, a harness artefact seen in old and new builds.
4. The stalled wasm `common` rebuild: not reproduced; the first CI run (the owner's push and pull request) is the check, and the owner reopens it with the log if it stalls.
