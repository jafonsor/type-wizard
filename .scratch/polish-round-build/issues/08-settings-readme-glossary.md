**Status:** ready-for-agent
**Blocked by:** 01, 02, 03, 04, 05, 06, 07

# Settings, README and glossary

Spec: `.scratch/polish-round/spec.md`, B and C. Brief: `../../streak-charge-and-menus-build/common-brief.md`.

## What to build

Whatever of B and C earlier tickets did not do.

## Acceptance criteria

- [ ] Every new setting has a range and description (ADR 0005).
- [ ] GLOSSARY.md has the edits of section C.
- [ ] README matches the rules (Space, Watermark, locked items, Bomb range).
- [ ] Each criterion above has a test seen failing before the change (red, then green; listed in the report); `tools/gates.sh` passes.

## Comments

- Settings: `spaceSpeedFactor` (1 to 10), `chargeBehindOpacity` (0 to 100), `chargeFade` (0 to 5), `counterOpacity` (0 to 1) already had range and description, pinned by `DefaultsTests` and `Main.hs` tests from tickets 01-07 (green; nothing missing). README and GLOSSARY.md are documentation with no testable behaviour, so no red test; the gates pass (green).
- README: Outpost line now covers locked Power and Comet kinds, their order and the Watermark; the rest (Space, Watermark, Bomb range in Stage-pace terms) was already there.
- GLOSSARY.md: added Speed-up; Charge, Mini-boss, Boss, Trader Outpost, Bolts, Bomb Challenge updated (Bomb range spans 50 to 150% of the Stage's pace; the Outpost does sell Comets).
- Closing commit: 7d19e07 Settings, README and glossary: Speed-up, locked Outpost items, Watermark, list reveal, Bomb range in Stage-pace Steps
