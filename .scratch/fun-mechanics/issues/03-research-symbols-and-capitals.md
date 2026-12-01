Type: research
Status: resolved
Blocked by:

# Typing symbols and capitals in the browser

## Question

Which symbols and capital letters can a browser game read reliably across keyboard layouts and operating systems?

1. What does `KeyboardEvent.key` report for printable symbols and shifted letters across layouts (US, UK, and European layouts that need AltGr or Option, or have dead keys), and in the major browsers?
2. Which printable ASCII symbols can be typed on common layouts without dead keys, and which need dead keys, AltGr (reported as Ctrl+Alt on Windows) or Option?
3. How should Shift, Caps Lock, dead keys and composition events be handled, and which key combinations does the browser take for itself?

Local facts to start from: `static/src/js/keys.js` ignores keys with Ctrl, Meta or Alt, lowercases letters, and the glyph atlas draws printable ASCII `!` to `~` (README, "Renderer" and "Typing").

Feeds "Symbol and capital Enemies". Findings: `.scratch/fun-mechanics/research/03-symbols-and-capitals.md`.

## Answer

Full findings: [research/03-symbols-and-capitals.md](../research/03-symbols-and-capitals.md). From specs, browser source and layout data; nothing was tested in a real browser.

- `KeyboardEvent.key` gives the layout's character with Shift, Caps Lock and AltGr applied, so matching on it is layout independent. A dead key reports `"Dead"`: ignore it and judge the next keydown.
- Unshifted or Shift on every sampled layout: ``! % ( ) + , - . / : = ? _``. Capitals A to Z are Shift on every sampled Windows and macOS layout (Turkish I needs care; Linux letters unchecked).
- ``* ; & < >`` rarely need AltGr or Option; ``# $ @ [ \ ] { | }`` often do. ``" ' ^ ` ~`` are dead keys on some layouts, and a few symbols are missing from some layouts.
- Compare case exactly from `key`, never from `shiftKey`.
- `static/src/js/keys.js` drops keys with `altKey`, so every macOS Option symbol is lost today.
- No reserved browser shortcut found collides with printable keys (Chromium, Firefox); Safari is unverified.
