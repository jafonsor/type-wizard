# Typing symbols and capitals in the browser

Research for `.scratch/fun-mechanics/issues/03-research-symbols-and-capitals.md`, 2026-11-28.

Evidence labels: **[spec]** W3C or MDN text; **[source]** browser engine source code; **[layout]** computed from layout data (method under "Layout data"); **[inference]** my conclusion; **[unverified]** not confirmed. No browser was run with a physical keyboard, so all browser behaviour below comes from specs and source, not observation.

## Short answers

**1. What does `KeyboardEvent.key` report?** The character the active layout produces with Shift, Caps Lock and AltGr applied: `"a"`, `"A"`, `"@"`. A dead key reports `"Dead"`. Matching on `key` is therefore layout independent; `code` and `shiftKey` are not needed. The differences that matter are the modifier flags: macOS Option sets `altKey`; AltGr on Linux, and on Windows in current Chromium and Firefox, sets the `AltGraph` modifier and leaves `ctrlKey` and `altKey` false when it produces a character. The ticket's "AltGr (reported as Ctrl+Alt on Windows)" is what Windows does underneath, not what these two browsers expose.

**2. Which symbols are reliable?** Capitals A–Z: Shift on every sampled Windows and macOS layout (Turkish needs care). Symbols, over 26 Windows, 40 macOS and 21 Linux layouts:

| Set | Symbols | Meaning |
|---|---|---|
| Safest (13) | ``! % ( ) + , - . / : = ? _`` | Unshifted or Shift on every sampled layout. |
| Usually Shift, rarely AltGr/Option | ``* ; & < >`` | AltGr/Option on a few layouts (Czech, Hungarian and a few others); `<` `>` are missing on one macOS layout on ANSI hardware. |
| Often AltGr/Option, no dead key | ``# $ @ [ \ ] { \| }`` | German, French, Spanish, Nordic and other players need AltGr or Option. `[ ] \|` are missing from Windows "Polish (214)", and `\ \|` from some macOS layouts on ANSI hardware. |
| Dead key on US-International-style layouts | `"` `'` | Direct elsewhere; need dead key then Space on Windows and macOS US-International and macOS "Brazilian". |
| Dead key on many layouts | ``^ ` ~`` | Avoid. (`` ` `` and `~` are not on the Windows Italian layout at all.) |

All of ``! # $ % & ( ) * + , - . / : ; < = > ? @ [ \ ] _ { | }`` (27) can be typed without a dead key on every sampled layout where they exist (macOS figures are for ISO hardware; exceptions above).

**3. Shift, Caps Lock, dead keys, composition, browser shortcuts?** Compare `event.key` with the expected character exactly and never derive case from `shiftKey`; Caps Lock then needs no logic, only perhaps an on-screen hint. Ignore `"Dead"` (no Typo, no `preventDefault`) and judge the next keydown, which in the cases verified from source carries the composed character. Do not depend on composition events and do not discard events because `isComposing` is true. The browser-reserved shortcuts verified here (Chromium, Firefox) all use Ctrl/Cmd, Alt or function keys, so none collides with printable typing; the one collision found is Firefox quick find, which `preventDefault` suppresses. `keys.js` must change: its `altKey` filter drops every Option symbol on macOS.

## 1. What `key` reports

### Rules

- `key` is the current value "with consideration to the current state of all active keys and key input modes (including shift modes), as reflected in the operating-system mapping of the keyboard". Authors are told not to assume a relationship between a key's shifted and unshifted values. **[spec]** [UI Events, Keyboard Event key Values](https://www.w3.org/TR/2026/WD-uievents-20260221/#keys-keyvalues)
- Selection order: a named value, else the produced character string; if modifiers other than the glyph modifiers (Shift, CapsLock, AltGr) stop a character being produced, the character without them. **[spec]** [UI Events key values, selecting key values](https://www.w3.org/TR/uievents-key/#selecting-key-attribute-values)
- A dead key is `"Dead"`; the specific accent is not in `key`. **[spec]** same section; [MDN `key`](https://developer.mozilla.org/en-US/docs/Web/API/KeyboardEvent/key)
- Operating systems may simulate AltGraph with Control+Alt; implementations "are encouraged to use the AltGraph modifier key". **[spec]** [UI Events, modifier keys](https://www.w3.org/TR/2026/WD-uievents-20260221/#keys-modifiers)

### Layouts

The layout decides which physical keys yield a character, not what `key` says: US Shift+2, UK Shift+`'`, German AltGr+Q and French AltGr+0 all produce `"@"`. **[layout]** (section 2) **[inference]** for the browser result, from the rules above.

### Modifier flags for third-level characters

| Platform | How the character is typed | `ctrlKey` / `altKey` | `getModifierState("AltGraph")` | Evidence |
|---|---|---|---|---|
| Windows, Chromium | AltGr, or Ctrl+Alt standing in for it | false / false when a character results | true | **[source]** [`events_win_utils.cc` L453](https://github.com/chromium/chromium/blob/main/ui/events/win/events_win_utils.cc#L453): right Alt on an AltGraph layout sets only AltGr. [`platform_key_map_win.cc` L308–327](https://github.com/chromium/chromium/blob/main/ui/events/keycodes/platform_key_map_win.cc#L308): Control+Alt is replaced by AltGraph when it yields a printable key. |
| Windows, Firefox | same | false / false when a character or dead key results | true | **[source]** [`KeyboardLayout.cpp` L844–856](https://github.com/mozilla-firefox/firefox/blob/0a8b275f07ab736d8d16f06232ec190270d51f25/widget/windows/KeyboardLayout.cpp#L844) and [L1658–1670](https://github.com/mozilla-firefox/firefox/blob/0a8b275f07ab736d8d16f06232ec190270d51f25/widget/windows/KeyboardLayout.cpp#L1658) |
| Linux, Firefox | AltGr (XKB level 3) | Not set by AltGr itself | true | **[source]** [`nsGtkKeyUtils.cpp` L1107](https://github.com/mozilla-firefox/firefox/blob/0a8b275f07ab736d8d16f06232ec190270d51f25/widget/gtk/nsGtkKeyUtils.cpp#L1107). That Ctrl/Alt stay false is **[inference]**. |
| Linux, Chromium | AltGr | Not set by AltGr itself **[unverified]** | true | **[source]** AltGr is its own flag in [`blink_event_util.cc` L290](https://github.com/chromium/chromium/blob/main/ui/events/blink/blink_event_util.cc#L290) |
| macOS, Chromium | Option | false / **true** | not set by Option | **[source]** [`web_input_event_builders_mac.mm` L95](https://github.com/chromium/chromium/blob/main/components/input/web_input_event_builders_mac.mm#L95) |
| macOS, Firefox | Option | false / **true** | **true** | **[source]** [`nsCocoaUtils.mm` L747–752](https://github.com/mozilla-firefox/firefox/blob/0a8b275f07ab736d8d16f06232ec190270d51f25/widget/cocoa/nsCocoaUtils.mm#L747); [MDN `getModifierState`](https://developer.mozilla.org/en-US/docs/Web/API/KeyboardEvent/getModifierState) |
| macOS, Safari | Option | false / true **[unverified]** | **[unverified]** | `key` is taken from `NSEvent.characters`, so it is the Option character: **[source]** [`PlatformEventFactoryMac.mm` L259–299](https://github.com/WebKit/WebKit/blob/1657f731e4c57e3dd4f218ebba66e66d24acb16c/Source/WebCore/platform/mac/PlatformEventFactoryMac.mm#L259) |

Notes:

- MDN's Firefox table says Windows reports `AltGraph` when "both Alt and Ctrl keys are pressed". The current source above is narrower (Ctrl+Alt counts only when it produces a character or dead key); I followed the source.
- Older browser versions and other engines may still report Ctrl+Alt on Windows. **[unverified]**; checking `getModifierState("AltGraph")` as well as the flags costs little.
- Edge and other Chromium browsers are assumed to behave as Chromium. **[inference]**
- With Control held on macOS, Chromium, Firefox and WebKit report a printable character, but the details differ. Irrelevant if Ctrl stays ignored.

## 2. Which symbols can be typed

### Layout data

- **Windows:** [Unicode CLDR release-43 `keyboards/windows`](https://github.com/unicode-org/cldr/tree/release-43/keyboards/windows), the files' platform version "10". A Unicode Consortium extraction, not Microsoft's own files, and a snapshot; newer layouts (for example the French "standard AZERTY") are not covered. A character counts as dead when its key starts a transform and is not marked `transform="no"`.
- **macOS:** read from the layouts installed on macOS 27.2.1 with the Carbon `UCKeyTranslate` call, keyboard types 40 (ANSI) and 41 (ISO). Main keys only (no numeric keypad).
- **Linux:** [xkeyboard-config `symbols/`](https://gitlab.freedesktop.org/xkeyboard-config/xkeyboard-config/-/tree/f4d3ed8bb830e4b695408fe1df5b3cb038b97926/symbols), the `pc105` base plus the default or `basic` section of each country file (section shown in the table), levels 1–4, includes resolved by a simplified parser. Distributions and desktops may select other variants.
- Not covered: non-Latin layouts, Colemak and other alternatives on Windows/Linux, ChromeOS, custom layouts. The parsing scripts were temporary and are not in the repository.

In the tables, symbols not listed in a row are unshifted or Shift. "AltGr/Option" includes AltGr+Shift and Option+Shift.

### Windows

| Windows layout (CLDR) | Needs AltGr | Only through a dead key | Not on the layout |
|---|---|---|---|
| US | - | - | - |
| United States-Dvorak | - | - | - |
| United Kingdom | - | - | - |
| United States-International | - | ``" ' ^ ` ~`` | - |
| German | ``@ [ \ ] { \| } ~`` | `` ^ ` `` | - |
| French | ``# @ [ \ ] ^ { \| }`` | `` ` ~ `` | - |
| Spanish | ``# @ [ \ ] { \| }`` | ``^ ` ~`` | - |
| Latin American | ``@ \ ~`` | `` ^ ` `` | - |
| Italian | ``# @ [ ] { }`` | - | `` ` ~ `` |
| Portuguese | ``@ [ ] { }`` | ``^ ` ~`` | - |
| Portuguese (Brazil ABNT) | - | ``^ ` ~`` | - |
| Swiss German | ``# @ [ \ ] { \| }`` | ``^ ` ~`` | - |
| Swiss French | ``# @ [ \ ] { \| }`` | ``^ ` ~`` | - |
| Belgian French | ``# @ [ \ ] ^ { \| }`` | `` ` ~ `` | - |
| Belgian (Comma) | ``# @ [ \ ] ^ { \| }`` | `` ` ~ `` | - |
| Dutch | ``\ { }`` | ``^ ` ~`` | - |
| Swedish | ``$ @ [ \ ] { \| }`` | ``^ ` ~`` | - |
| Finnish | ``$ @ [ \ ] { \| }`` | ``^ ` ~`` | - |
| Norwegian | ``$ @ [ ] { }`` | ``^ ` ~`` | - |
| Danish | ``$ @ [ \ ] { \| }`` | ``^ ` ~`` | - |
| Icelandic | ``@ [ \ ] { \| } ~`` | `` ^ ` `` | - |
| Polish (Programmers) | - | ``~`` | - |
| Polish (214) | ``$ @ \ ` { } ~`` | ``^`` | ``[ ] \|`` |
| Czech | ``# $ & * < > @ [ ] { } ~`` | `` ^ ` `` | - |
| Hungarian | ``# $ & * ; < > @ [ \ ] ` { \| } ~`` | ``^`` | - |
| Turkish Q | ``# $ @ [ \ ] { \| }`` | ``^ ` ~`` | - |

### macOS (ISO hardware; the last column lists where ANSI hardware differs)

29 of the 40 sampled layouts; the short-answer sets are computed over all 40. Names in parentheses are Apple's input source IDs after `com.apple.keylayout.`.

| macOS layout | Needs Option | Only through a dead key | Not on the layout | Differs on ANSI hardware |
|---|---|---|---|---|
| U.S. (`US`) | - | - | - | - |
| ABC (`ABC`) | - | - | - | - |
| ABC – Extended (`USExtended`) | - | - | - | - |
| U.S. International – PC (`USInternational-PC`) | `` ` `` | ``" ' ^ ~`` | - | - |
| Dvorak (`Dvorak`) | - | - | - | - |
| British (`British`) | ``#`` | - | - | - |
| German (`German`) | ``@ [ \ ] { \| }`` | ``^ ` ~`` | - | - |
| Austrian (`Austrian`) | ``@ [ \ ] { \| }`` | ``^ ` ~`` | - | - |
| Swiss German (`SwissGerman`) | ``# @ [ \ ] ^ { \| }`` | `` ` ~ `` | - | - |
| Swiss French (`SwissFrench`) | ``# @ [ \ ] ^ { \| }`` | `` ` ~ `` | - | - |
| French (`French`) | ``[ \ ] { \| }`` | ``^ ` ~`` | - | ``# @`` Option |
| Belgian (`Belgian`) | ``[ \ ] { \| }`` | ``^ ` ~`` | - | ``# @`` Option |
| Spanish (`Spanish-ISO`) | ``# @ [ \ ] { \| }`` | ``^ ` ~`` | - | ``\`` absent |
| Latin American (`LatinAmerican`) | ``@ \ ^ ` ~`` | - | - | ``< >`` absent |
| Italian (`Italian-Pro`) | ``# @ [ ] ` { } ~`` | - | - | ``\ \|`` absent; `` ` `` dead |
| Italian – QZERTY (`Italian`) | ``[ \ ] { \| }`` | ``^ ` ~`` | - | ``# @`` Option |
| Portuguese (`Portuguese`) | ``@ [ ] { }`` | ``^ ` ~`` | - | - |
| Brazilian (`Brazilian-Pro`) | `` ` `` | ``" ' ^ ~`` | - | - |
| Brazilian – ABNT2 (`Brazilian-ABNT2`) | ``^ ` ~`` | - | - | ``\`` Option; ``\|`` absent |
| Dutch (`Dutch`) | - | - | - | - |
| Swedish (`Swedish-Pro`) | ``$ @ [ \ ] ^ ` { \| }`` | ``~`` | - | - |
| Finnish (`Finnish`) | ``$ @ [ \ ] ^ ` { \| }`` | ``~`` | - | - |
| Norwegian (`Norwegian`) | ``[ \ ] ^ ` { \| }`` | ``~`` | - | ``'`` Option |
| Danish (`Danish`) | ``@ [ \ ] ^ { \| }`` | `` ` ~ `` | - | ``$`` Option |
| Icelandic (`Icelandic`) | ``@ [ \ ] ^ { \| } ~`` | `` ` `` | - | - |
| Polish (`PolishPro`) | - | - | - | - |
| Czech (`Czech`) | ``# $ & ' ; @ [ ] ^ { } ~`` | - | - | ``< >`` Option |
| Hungarian (`Hungarian`) | ``# $ & ; < > @ [ \ ] ^ ` { \| } ~`` | - | - | - |
| Turkish Q (`Turkish-QWERTY-PC`) | ``# $ @ [ \ ] ^ { \| } ~`` | `` ` `` | - | ``"`` absent |

### Linux (XKB)

| XKB file (section) | Needs AltGr | Only through a dead key |
|---|---|---|
| `us(basic)`, `gb(basic)`, `pl(basic)` | - | - |
| `de(basic)` | ``@ [ \ ] { \| } ~`` | `` ^ ` `` |
| `fr(basic)` | ``# @ [ \ ] ^ ` { \| }`` | - |
| `es(basic)` | ``# @ [ \ ] { \| } ~`` | `` ^ ` `` |
| `latam(basic)` | ``@ \ ~`` | `` ^ ` `` |
| `it(basic)` | ``# @ [ ] ` { } ~`` | - |
| `pt(basic)` | ``@ [ ] { }`` | ``^ ` ~`` |
| `br(abnt2)` | ``^ ` ~`` | - |
| `ch(basic)` | ``# @ [ \ ] { \| }`` | ``^ ` ~`` |
| `be(basic)` | ``# @ [ \ ] ^ { \| }`` | `` ` ~ `` |
| `nl(basic)` | ``\ ^ ` { } ~`` | - |
| `se(basic)`, `dk(basic)`, `fi(kotoistus)` | ``$ @ [ \ ] { \| }`` | ``^ ` ~`` |
| `no(basic)` | ``$ @ [ ] { }`` | ``^ ` ~`` |
| `is(basic)` | ``@ [ \ ] ^ ` { \| } ~`` | - |
| `cz(basic)` | ``# $ & * < > @ [ ] ^ ` { } ~`` | - |
| `hu(basic)` | ``# $ & * ; < > @ [ \ ] ^ ` { \| } ~`` | - |
| `tr(basic)` | ``# $ @ [ \ ] ` { \| } ~`` | - |

The US file also has dead-key variants such as [`us(intl)`](https://gitlab.freedesktop.org/xkeyboard-config/xkeyboard-config/-/blob/f4d3ed8bb830e4b695408fe1df5b3cb038b97926/symbols/us). The same national layout differs between systems (French `~`: dead on Windows and macOS, direct on Linux), so a rule cannot be written per country. **[layout]**

### Capitals

- A–Z are unshifted or Shift on all sampled Windows and macOS layouts. **[layout]** Linux letters were not checked **[unverified]**.
- **Turkish:** the `i` key gives `i` / `İ` and the dotless `ı` key gives `ı` / `I`. A Turkish player types capital `I` with Shift on `ı`, and `İ` (U+0130) is not ASCII. Lowercase `i` is also direct. **[layout]** (Windows Turkish Q, macOS `Turkish-QWERTY-PC`)
- The glyph atlas covers all 94 characters `!` to `~` (README, "Renderer"), so drawing is not a limit.

## 3. Handling modifiers, dead keys, composition and shortcuts

### Shift

Shift arrives as its own keydown (`key` `"Shift"`) before the character. A `keyup` can report a different case from its `keydown` if Shift is released first, so judge `keydown` only. **[spec]** [UI Events, modifier keys](https://www.w3.org/TR/2026/WD-uievents-20260221/#keys-modifiers)

### Caps Lock

`key` already includes it, and its effect differs by system:

- **Caps Lock + Shift:** gives lowercase on the sampled Windows layouts **[layout]** and on Linux's standard alphabetic key type (it maps Shift and Lock singly; [unlisted combinations give level one](https://www.x.org/releases/current/doc/kbproto/xkbproto.html#Key_Types); [`types/basic`](https://gitlab.freedesktop.org/xkeyboard-config/xkeyboard-config/-/blob/f4d3ed8bb830e4b695408fe1df5b3cb038b97926/types/basic)) **[inference from both]**. On macOS it stays uppercase on the sampled layouts, except "French – Numerical". **[layout]**
- **Caps Lock on digits and symbols:** on Windows German, French and both Belgian layouts it also changes the number row and some punctuation (German `1` becomes `!`; French `&` becomes `1`). On macOS this happens on a few layouts, for example "French – Numerical" and "Italian – QZERTY". **[layout]**
- `getModifierState("CapsLock")` can drive a hint. Support differs by platform in Firefox ([MDN](https://developer.mozilla.org/en-US/docs/Web/API/KeyboardEvent/getModifierState)); test before relying on it. **[unverified]**

### Dead keys

Sequence in the spec: keydown `"Dead"`, `compositionstart`, then a keydown carrying the combined character **with `isComposing` true**, then `compositionend`. **[spec]** [UI Events, dead keys](https://www.w3.org/TR/2026/WD-uievents-20260221/#keys-dead). What the second keydown holds in practice:

| Browser, system | Dead key then Space or a combinable letter | Dead key then a letter that does not combine | Evidence |
|---|---|---|---|
| Chromium, Windows | the produced character (`"^"` after Space, `"á"`) | the base letter | **[source]** one following `WM_CHAR` replaces `key`; with two it is left alone: [`input_method_win_base.cc` L236–240](https://github.com/chromium/chromium/blob/main/ui/base/ime/win/input_method_win_base.cc#L237), [`set_character` in `event.h`](https://github.com/chromium/chromium/blob/main/ui/events/event.h#L871). [WebKit bug 204672](https://bugs.webkit.org/show_bug.cgi?id=204672) (2019) reports `key:á` in Chrome and Firefox. |
| Firefox, Windows | the produced character | both characters in one string, e.g. `"^q"` | **[source]** [`KeyboardLayout.cpp` L4063–4160](https://github.com/mozilla-firefox/firefox/blob/0a8b275f07ab736d8d16f06232ec190270d51f25/widget/windows/KeyboardLayout.cpp#L4063), [L2116](https://github.com/mozilla-firefox/firefox/blob/0a8b275f07ab736d8d16f06232ec190270d51f25/widget/windows/KeyboardLayout.cpp#L2116) |
| Chromium, macOS | the produced character | the base letter (last character read) | **[source]** [`keyboard_code_conversion_mac.mm` L860–881](https://github.com/chromium/chromium/blob/main/ui/events/keycodes/keyboard_code_conversion_mac.mm#L860) |
| Safari, macOS | the produced character | the whole string | **[source]** WebKit `keyForKeyEvent` (linked above) returns `NSEvent.characters`; that AppKit puts these strings there is **[inference]** |
| Firefox macOS; any Linux browser | **[unverified]** | **[unverified]** | The WebKit Windows port reports the plain letter (same bug), so engines do differ. |

Consequences **[inference]**:

- A dead-key symbol is readable (dead key, then Space, compare `key`) in the four cases read from source, without any text field or composition handling. It costs two presses.
- On US-International, a player typing `'` then `a` today sends `"Dead"` then `"á"`; `keys.js` reports both as `"Other"`, so neither the `'` nor the `a` counts. This only matters once Words contain `'`, `"`, `^`, `` ` `` or `~`.
- Whether composition events fire at all when no editable element has focus (our case: canvas page) is **[unverified]**. Key events alone are enough for the plan above.
- Do not call `preventDefault` on `"Dead"`; its effect on the pending composition is **[unverified]**.

### Composition and IMEs

Key events continue during composition with `isComposing` true ([UI Events](https://www.w3.org/TR/2026/WD-uievents-20260221/#events-composition-key-events)). MDN's advice to skip events with `isComposing` or `keyCode === 229` is aimed at IME text input ([MDN `keydown`](https://developer.mozilla.org/en-US/docs/Web/API/Element/keydown_event)); applied here it could discard the composed dead-key character. Exact matching already ignores `"Process"` and non-ASCII values. How an active CJK IME behaves on this page is **[unverified]**.

### Shortcuts the browser takes

- **Chromium reserved** (the page cannot override them): close tab/window, new tab, new window, new Incognito window, restore tab, switch tabs, quit (Ctrl/Cmd+W, T, N, Shift+N, Shift+T, Ctrl+Tab, Ctrl+PageUp/PageDown and relatives). **[source]** [`kReservedCommandIds`](https://github.com/chromium/chromium/blob/main/chrome/browser/ui/accelerator_table.cc#L348). Nothing is reserved in app windows, and in fullscreen only leaving fullscreen or the app is (macOS with the toolbar showing differs): [`IsReservedCommandOrKey`](https://github.com/chromium/chromium/blob/main/chrome/browser/ui/browser_command_controller.cc#L371).
- **Firefox reserved:** new window, new tab, close tab/window, private window, quit, leaving fullscreen. **[source]** `reserved="true"` in [`browser-sets.inc.xhtml`](https://github.com/mozilla-firefox/firefox/blob/0a8b275f07ab736d8d16f06232ec190270d51f25/browser/base/content/browser-sets.inc.xhtml#L144)
- **Safari reserved shortcuts and operating system shortcuts:** **[unverified]**.
- **Firefox quick find:** plain `/` and `'` open it unless the event's default was prevented or Ctrl/Alt/Meta is held. With the "search when you start typing" preference (off by default) **any** character except Space does. **[source]** [`FindBarChild.sys.mjs` L90–115](https://github.com/mozilla-firefox/firefox/blob/0a8b275f07ab736d8d16f06232ec190270d51f25/toolkit/actors/FindBarChild.sys.mjs#L90), [default](https://github.com/mozilla-firefox/firefox/blob/0a8b275f07ab736d8d16f06232ec190270d51f25/browser/app/profile/firefox.js#L1544)
- Cancelling `keydown` suppresses the following text events ([UI Events, cancelable keys](https://www.w3.org/TR/2026/WD-uievents-20260221/#keys-cancelable-keys)).
- [`Keyboard.lock()`](https://developer.mozilla.org/en-US/docs/Web/API/Keyboard/lock) and [`getLayoutMap()`](https://developer.mozilla.org/en-US/docs/Web/API/Keyboard/getLayoutMap) are experimental with limited availability; nothing above needs them.

## What this means for `keys.js` and ticket 11

All **[inference]**, untested.

1. **Modifier filter.** `if (e.ctrlKey || e.metaKey || e.altKey) return;` passes AltGr characters on Linux and on current Windows Chromium/Firefox, but drops all macOS Option characters. A possible rule for printable characters only (Tab and the others keep today's filter):
   ```js
   var third = e.getModifierState("AltGraph") || (isMac && e.altKey && !e.ctrlKey);
   if (e.metaKey || ((e.ctrlKey || e.altKey) && !third)) return;
   ```
   `isMac` needs platform detection; a platform-free alternative is to allow `altKey` without `ctrlKey` only when `key` is an ASCII non-alphanumeric.
2. **Matching.** Accept `key` matching `/^[!-~]$/` and pass it unchanged; apply `toLowerCase()` only where the game wants case ignored. Today's `/^[a-zA-Z]$/` plus lowercasing would have to go for symbol and capital Enemies.
3. **`preventDefault`** every printable key the game consumes, not only `/` and `'`.
4. **Case rule.** If lowercase Words stay case-insensitive, Caps Lock stays harmless for them. If capital Enemies are strict, show a Caps Lock hint.
5. **Character set.** Default to the 13 safest symbols; offer wider sets as a setting. Avoid ``^ ` ~``; treat `"` and `'` as optional extras. No fixed set beyond the 13 is equally easy on every layout.
6. **Test by hand** before shipping, since nothing here was observed in a browser: macOS Option symbols (Chrome, Firefox, Safari), Windows German AltGr and US-International dead keys, and a Linux dead key.
