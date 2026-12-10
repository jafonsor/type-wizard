**Status:** done
**Blocked by:** none

# Furthest Stage stays clean, newer-save notice, WebGL message

From the review ticket "Saved progress and the Testing shortcuts" (`.scratch/fun-mechanics-review/issues/07-saves-and-testing-shortcuts.md`). Spec section 18 has the rules.

## What to build

- The Starting Stage testing shortcut never raises the saved Furthest Stage: a Round started from a later Stage than the Furthest Stage leaves it as it was until the Round itself reaches further.
- A save from a newer version shows one line on the menu: progress is from a newer version and will not be saved. Reset progress still overwrites it (as built).
- With no WebGL, the page shows a plain text message that the game needs WebGL, instead of a blank page.

## Acceptance criteria

- [x] A pure test: starting at Stage 5 with Furthest Stage 2 and dying in Stage 5 leaves Furthest Stage at 2; reaching Stage 6 raises it as normal play would.
- [x] A pure test: a newer-version save yields the notice text, an ordinary save yields none; Reset progress on a newer save writes an empty current-version save.
- [~] untestable: the WebGL message already existed (`renderer.js` error, `p.game-error` in `Frontend.Game`); not shown in a browser with WebGL off here because the dev server on 3003 accepted the websocket but sent nothing (wedged), so the orchestrator checks it on the ob-run page (Chrome flags `--disable-gpu --disable-3d-apis`).

## Comments

Closing commit: see `git log` (subject: "Keep the Furthest Stage clean under the Starting Stage shortcut and say when a newer save is not saved").
