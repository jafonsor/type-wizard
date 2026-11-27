# 01: The test build has 11 warnings

**What to build:** `common/test` compiles with no warnings, as the README's "Gates" policy asks.

**Blocked by:** None (can start immediately)

**Status:** done

Noted by the author for future work (2026-11-27).

- [x] A forced rebuild of the `common-test` derivation (README, "Gates") shows no warnings
- [x] `common-test` still passes, with the same number of cases

## Warnings at commit `b7ee03d`

| File in `common/test` | Lines | Warning |
|---|---|---|
| `SceneTests.hs` | 10 | unused import (`-Wunused-imports`) |
| `AnimationTests.hs` | 12 | unused import (`-Wunused-imports`) |
| `AnimationTests.hs` | 84 | `two` shadows a binding (`-Wname-shadowing`) |
| `AnimationTests.hs` | 204, 235, 249, 254, 259, 451, 476, 496 | partial `head` (`-Wx-partial`) |

## Comments

Done on 2026-11-27 on branch `calmer-view`, ahead of that feature, at the author's request (all 11 warnings).

- A forced rebuild of the `common-test` derivation compiles its 11 modules with 0 `.hs` warnings (11 before the change). The other `common`, `renderer`, `frontend` and `backend` derivations also show none.
- `common-test`: 503 cases before and after, 0 errors, 0 failures. `renderer-test`: 36.
- Not covered: Cabal's package-check lines (`languages-as-extensions`, `option-rtsopts`, `option-with-rtsopts`, `unknown-directory`) still print. They concern the cabal files, not modules, and the README's search does not count them.
