# 06: New saved progress

**What to build:** Saved progress takes its new shape. Total Points is gone: the Round's Points end with the Round, while Streak and Bonus are kept.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 2, 18)

**Blocked by:** None (can start immediately)

**Status:** done

- [x] The new save holds Streak, Bonus, Bolts, Hangar ranks and switches, Comet unlocks, the Furthest Stage and whether a Round was ever won, all empty to begin with
- [x] Today's save is migrated: Streak and Bonus are kept, Total Points is discarded, Bolts are 0
- [x] A save from a newer version is left untouched, and that page does not save progress
- [x] "Reset progress" clears all of it and leaves settings alone
- [x] Total Points no longer shows on the start page, the HUD or the Round Summary, and nothing is banked at Round end
- [x] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [x] Verified in a real browser against the built page

## Comments

**Shapes of the saved values** (`Game.Save`, version 2, all in the one record under the build's save key):

| Field | Type | Empty | Held to |
|---|---|---|---|
| Streak, Bonus, Bolts | `Int` | 0 | 0 to `countCeiling` (1,000,000,000: it must fit the wasm build's 32-bit `Int`) |
| Hangar ranks and switches | `Map Upgrade Owned`, `Owned {rank :: Int, switchedOn :: Bool}`, `Upgrade = MaxLife / GracePeriod / SlowerEnemies / MorePoints` | no entries | an Upgrade is in the map only if owned: rank 1 to `rankCeiling` (99), rank 0 or less is dropped; a missing switch reads as on. Not owned has rank 0, so an impossible "switched off but unowned" is unrepresentable |
| Comet unlocks | `Set CometKind`, `Shockwave / Freeze / Jackpot` | none | unknown kinds are ignored |
| Furthest Stage | `Maybe Int` | `Nothing` (before the first Round) | 1 to `stageCeiling` (18) |
| A Round ever won | `Bool` (`won`) | `False` | |

Stored as `{"version":2,"streak":..,"bonus":..,"bolts":..,"hangar":{"maxLife":{"rank":1,"on":true}},"comets":["freeze"],"furthestStage":null,"won":false}`.

- **Extending.** A new Upgrade or Comet kind is one constructor and its key in `upgradeKey` or `cometKey` (the compiler asks for it); the codec, the clamping and the tests that walk `[minBound .. maxBound]` follow, and no version change is needed. Ticket 21 (Hangar) writes ranks and switches; Stage tickets write `furthestStage` and `won`.
- **Rank ceiling.** The maximum Hangar ranks are settings (spec section 17), so the save cannot cut to them: it only stops what no setting could allow (99). Cutting ranks above a lowered maximum, with no refund, is the Hangar ticket's (21).
- **Stage ceiling.** 18 is the spec's fixed number of Stages; ticket 10 may point `stageCeiling` at its table.
- **Version 1 migration:** Streak and Bonus kept (the game still re-derives the Bonus from the Streak at Round start), Total Points discarded, everything else empty. It runs in both builds, each on its own key (`BuildTests`). The migrated record is stored as version 2 when the page first writes after loading, which is at load.
- **A newer version.** `decodeSave` returns `FromNewerBuild`; the page holds a `SaveSlot {slotSave, slotWritable}` (above the pages, in `Frontend.Page`), which is the empty save and not writable for it; `slotText` is `Nothing` for it, so `Frontend.Storage.storeSave` writes nothing. The page plays, and keeps Streak and the rest in memory only.
- **Reset progress on a newer build's record.** Decided: it overwrites it (the empty version 2 save), and the slot is writable again, since the owner asked for it with two clicks. This is the one thing that does.
- **Questions for the owner.** (1) A page with a newer-version save shows nothing about it (only a `data-save-locked` attribute on the Start page, for the checks). Should it say so in words? (2) Garbage in storage is replaced by the empty save at load, as before; a newer-version record is not.
- **Removed:** Total Points on the Start page, the HUD (the "Total" line; "Points" stays where it was), the Round Summary (the row), `GameState.totalPoints`, `RoundResult.resTotalPoints`, `bankRound`, the debug hook's `totalPoints`, and the page's `goRoundEnded` (the only user of it was banking). `roundEnded` stays, tested, for the Round-end tickets.

### Review, 2026-12-01

- Gates rerun on both builds and both suites: 662 and 36 cases, no failures; forced rebuild with no warnings in our modules.
- Four rules broken at once (no migration of version 1, a newer record offered for storing, Reset keeping the lock, Bolts not clamped) gave 8 failures in the tests meant to catch the first three. The Bolts clamp on encoding has no test of its own: loading clamps it too, so the mutant changed nothing a test reads. Left as it is.
- Browser, both builds exported under one origin: the deployed build with a stored version 1 record (migrated, Streak kept, no Total Points anywhere, nothing banked at Round end, Reset progress writes the empty save) and with version 99 (left byte for byte through load, Kill and Round end; Reset overwrites it); the local build with version 99 passed. The other records (version 2, garbage, none) were run by the agent only.
- Open for the owner: a page holding a newer build's save says nothing to the player (only a `data-save-locked` attribute); whether it should say so in words.
