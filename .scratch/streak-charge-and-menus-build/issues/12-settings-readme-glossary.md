**Status:** ready-for-agent
**Blocked by:** 01, 02, 03, 04, 05, 06, 07, 08, 09, 10, 11

# Settings, README and glossary

Spec: `.scratch/streak-charge-and-menus/spec.md`, B and C, and its section E item 12. Brief: `../common-brief.md`.

## What to build

Whatever of B and C earlier tickets did not do: new settings with ranges and one-sentence descriptions (ADR 0005), removed settings, glossary edits, README text, tests of removed rules replaced.

## Acceptance criteria

- [ ] Every new setting in B has a range and description; removed ones are gone.
- [ ] GLOSSARY.md has the edits of section C.
- [ ] README matches the rules; no test pins a removed rule.
- [ ] Each criterion above has a test seen failing before the change (red, then green; listed in the report); `tools/gates.sh` passes.

## Comments
