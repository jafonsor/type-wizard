Type: grilling
Status: open
Blocked by: 

# Start-up delay, word list and the CI

## Question

1. First Enemy appears about 0.54 s later on a fresh page load with the 14-letter list (median 844 to 1,381 ms). `.scratch/first-enemy-delay/issues/01` is still needed.
2. Offensive-looking words remain in the word list (ticket 03).
3. A Tick is sometimes applied only at the next wasm call when requestAnimationFrame is stepped by hand (old and new builds).
4. The forced rebuild of wasm `common` stalled once (not reproduced). CI has never run on this branch: push, Pages and the workflow are the owner's.

Detail: `.scratch/fun-mechanics-build/HANDOVER.md` open items 1 to 5.
