Type: grilling
Status: resolved
Blocked by: 

# Saved progress and the Testing shortcuts

## Question

1. The Testing setting "saved Bolts" sets the saved Bolts once, when an edit takes it above 0, and never reads the save back. Is that what "edited as a testing shortcut" meant?
2. The Starting Stage shortcut writes to the local Furthest Stage. Keep that, or keep the Furthest Stage clean?
3. A save from a newer version shows no words, only `data-save-locked`. What should the player see?
4. Reset progress overwrites a newer record (the agent's call). Wanted?
5. With no WebGL there is no menu or Settings (menus are on the canvas). Is a fallback needed?
6. `roundEnded` was removed in the cleanup; the rule "a re-emitted Over state yields no second result" lost its only test with it.

Detail: tickets 05, 06, 08 and 20 Review notes; ticket 27 file, code review section.

## Answer

1. Saved Bolts: kept as built (one write, never read back).
2. Starting Stage keeps the Furthest Stage clean: [ticket 32](../../fun-mechanics-build/issues/32-furthest-stage-notice-and-webgl-message.md).
3. A newer save shows a one-line notice (ticket 32).
4. Reset progress overwrites a newer record: kept.
5. No WebGL: a plain text message (ticket 32).
6. The lost test is restored: [ticket 33](../../fun-mechanics-build/issues/33-restore-over-state-test.md).
