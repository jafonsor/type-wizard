Type: grilling
Status: resolved
Blocked by: none (06 resolved)

# Showing costs the Player can't pay

## Question

Settle how an unaffordable cost looks in the Trader Outpost and the Hangar, using the look chosen for typable words: the muted colour, the "N more" line, the shake, and how a Bolts cost, a Points cost and a maxed rank show. Check how it reads next to the typable-word look and at narrow windows.

Note from ticket 06: shops are a circle of Enemies; an unaffordable item is a grey Enemy with its word still typable. Also check the 320 px Hangar of 11 Enemies.

## Answer

Settled with the owner, 2026-12-11. There is no "N more" line anywhere: the disabled look alone says an item cannot be bought.

- **Unaffordable item** (Trader Outpost in Points, Hangar in Bolts): a grey, muted Enemy (sprite and `[word]` at about 40% opacity), the price line kept at normal brightness so the cost stays readable. The word stays typable and typed letters still turn gold. No red (red stays for Typos and Lock).
- **Typing an unaffordable or unavailable word**: the Enemy plays a short shake error animation (about 0.3 s); no message, no Shot, no Typo, no sound; the word resets. The Outpost's "why" message line is removed.
- **Other cases that cannot be bought** (maxed rank, a Comet kind or Power already unlocked, `repair` with no empty Life, `bomb` with 2 held): the Enemy returns dimmed with a label in place of the price: "maxed", "owned", "full", "held 2/2". Typing its word shakes it as above.
- **Hangar**: same look as the Outpost, in Bolts. A free switch (`Hull`, `Shockwave`, ...) is never muted.
- **320 px Hangar of 11 Enemies**: not checked now; owner ruled narrow windows out of scope (see map), so it is no criterion. If words overlap, the ring shrinks as one (as spec section 359 says) down to a floor, and the price lines drop first.
- Changes to the spec: section 9's "an item that cannot be bought says why" becomes the disabled look plus shake; section 14 screens lose the message line.
