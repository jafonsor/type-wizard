Type: prototype
Status: resolved
Blocked by: none

# Points and Bolts counter

## Question

On the Outpost (Points) and in the Hangar (Bolts) the current amount is hard to find. Prototype about 4 creative placements or treatments, with screenshots, and let the owner pick one. Check overlap at narrow windows.

## Answer

Owner chose the **Watermark** (prototype variant E, `prototypes/02-counter.html?screen=outpost&variant=E`, screenshots `prototypes/02-{outpost,hangar}-E-*.png`): on the Outpost (Points) and in the Hangar (Bolts) the current amount is a huge number drawn behind the Player's ship, centred on it.

- It sits behind everything else (icons, words, texts, prices, the ship), is faint (prototype: gold at about 9% opacity) and never takes part in typing.
- Its size follows the window width (prototype: `clamp(120px, 32vw, 420px)`), so it stays behind the ship at narrow windows; the implementer checks overlap there (`common-brief.md`, "Overlap").
- A small gold currency word ("Points" / "Bolts") sits under the ship's centre, as in the prototype, so the number is not anonymous.
- It shows the live amount: it changes when a purchase is made, with no animation required.
- Replaces the existing small Points line (Outpost) and Bolts text (Hangar). The in-Round Points Counter (HUD, rises one per Plus Sign) is unchanged.
