# 04: Every setting shows its description

**What to build:** Each value on the settings page has a short sentence under it saying what it does.

**Source:** `.scratch/calmer-view/spec.md` (section 5), ADR 0005

**Blocked by:** 01, 02

**Status:** ready-for-agent

- [ ] Every field in every group, colours included, has one short sentence; for numbers it says what changing the value does where that is not obvious
- [ ] The sentence lives with the field's other metadata, so a field cannot be added without one; a test checks that none is empty
- [ ] Each sentence is checked against how the code uses the value, and describes the behaviour after tickets 01 and 02
- [ ] The sentence is always visible, small and muted, under its control, and legible in the light and dark colour schemes (checked in headless Chrome)
- [ ] Group headings, buttons and "Saved progress" get none
- [ ] All the sentences are listed in this ticket for the author to review
