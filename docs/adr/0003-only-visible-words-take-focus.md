# Only a Visible Word can take Focus

Typing could Focus an Enemy nobody could see and send the Camera after it. Focus now goes only to a Visible Word: one with some part of its text inside what the screen shows at the moment of the key press. A letter that matches only hidden Words is ignored, like a letter that matches nothing: it is not a Keystroke and not a Typo. The Camera and aspect are those of the last frame drawn, but Enemy positions are one step newer, and the text's rectangle is a little larger than the ink, so a Word can be selected just before it is seen.

## Considered Options

- **The whole Word must be visible:** rejected, the Camera's bring-into-view rule would have almost nothing to do.
- **A maximum distance from the Player:** rejected, it does not match a rectangular screen.
