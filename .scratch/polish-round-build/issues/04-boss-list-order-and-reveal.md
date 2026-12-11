**Status:** ready-for-agent
**Blocked by:** none

# Mini-boss and Boss lists: draw order and reveal

Spec: `.scratch/polish-round/spec.md`, A4. Brief: `../../streak-charge-and-menus-build/common-brief.md`.

## What to build

Lower Words go below everything and stay hidden until the top Word is Visible.

## Acceptance criteria

- [ ] Words below the top one are drawn below Enemy bodies and every other Word.
- [ ] They are not drawn while the top Word is not Visible, including a Boss entering from the top; they appear once it is.
- [ ] The squares for hidden Words and the top Word's colours are unchanged.
- [ ] Each criterion above has a test seen failing before the change (red, then green; listed in the report); `tools/gates.sh` passes.

## Comments
