# 01: The test build has 11 warnings

**What to build:** `common/test` compiles with no warnings, as the README's "Gates" policy asks.

**Blocked by:** None (can start immediately)

**Status:** needs-triage

Noted by the author for future work (2026-11-27).

- [ ] A forced rebuild of the `common-test` derivation (README, "Gates") shows no warnings
- [ ] `common-test` still passes, with the same number of cases

## Warnings at commit `b7ee03d`

| File in `common/test` | Lines | Warning |
|---|---|---|
| `SceneTests.hs` | 10 | unused import (`-Wunused-imports`) |
| `AnimationTests.hs` | 12 | unused import (`-Wunused-imports`) |
| `AnimationTests.hs` | 84 | `two` shadows a binding (`-Wname-shadowing`) |
| `AnimationTests.hs` | 204, 235, 249, 254, 259, 451, 476, 496 | partial `head` (`-Wx-partial`) |
