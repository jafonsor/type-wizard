Type: grilling
Status: resolved
Blocked by: 

# Comet rules the spec left open

## Question

Decide each; change the spec where the answer differs.

1. A Comet touching the Player is removed even in the Grace Period, where it costs no Life. Should it pass through instead?
2. Should a Boss or Mini-boss resist the Shockwave push? Today it reuses Push back's slide and cancels a Mini-boss's own slide.
3. A Comet under an earlier Jackpot pays double for its own Kill (only its own effect never doubles it). Wanted?
4. Jackpot is a per-Enemy time, so an Enemy that arrives later is not under it. Wanted?
5. The unlock card in the Hangar has no switch, and Stage 1 never has Comets (a kind is bought in a Break). Wanted?
6. Freeze and push back (Powers and Comets) also act on other Comets, Power Enemies, Bolt Enemies and Mini-bosses in reach, which keep their marks. Wanted?
7. "A Focus survives the push" cannot happen today (a Kill drops the Focus), so it has no test; it will matter if a push ever reaches a Focused Enemy.
8. The burst (1.5 s) and the blast ring (0.9 s) are fixed constants, the implementers' values.

Detail: Review notes of tickets 24, 26 and 27.

## Answer

1. A Comet touching the Player is removed even in the Grace Period: kept.
2. Boss and Mini-boss are pushed by the Shockwave like any Enemy: kept.
3. A Comet under an earlier Jackpot pays double for its own Kill: kept.
4. Jackpot stays per Enemy; a later arrival is not doubled: kept.
5. Stage 1 without Comets kept; but the unlock card gets a switch, one per kind. An off kind is not sold or spawned.
6. Freeze and push back act on everything in reach, other Comets included: kept.
7. "A Focus survives the push" removed from the spec (it cannot happen).
8. Burst 1.5 s and blast ring 0.9 s accepted; the 0.9 s is now in the spec's fixed times.

Spec sections 13 and 17 updated. Code change: `.scratch/fun-mechanics-build/issues/30-comet-kind-switches.md`.
