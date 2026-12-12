// The key shim of the Game page (spec sections 4 and 7).
//
// `TypeWizardKeys.attach(canvas, callback)` listens to `keydown` on `window`
// for as long as `canvas` is attached to the document, and calls
// `callback("a".."z")`, `callback("A".."Z")`, `callback` of one of the thirteen
// Comet symbols (``! % ( ) + , - . / : = ? _``) or `callback("Tab")` once per
// Keystroke, and `callback("CapsOn")` or `callback("CapsOff")` when the Caps
// Lock state (`getModifierState("CapsLock")` at a keydown) differs from the
// one last reported (the first keydown reports it). It is the only
// key listener of the game, so the Start and Settings pages' keys (including
// Tab navigation) are untouched: the listener removes itself on the first
// event or frame at which the canvas has left the document, and, being
// removed before it looks at the key, it never prevents the default then.
//
// What it does with a key:
//   - Tab: `preventDefault` here (never in Haskell, which would be too late),
//     so focus cannot leave the page; reported as "Tab". Tab with Shift is
//     still a Tab. Tab with ctrl/meta/alt is left to the browser (tab switch).
//   - `/` and `'` (no ctrl/meta/alt): `preventDefault`, because Firefox opens
//     its quick-find bar on them and the bar would then take the letters
//     that follow. `/` is a Comet symbol and is reported as such; `'` is "Other". With a modifier they are left
//     to the browser. (Chrome has no such shortcut; checked there only for
//     the event being cancelled.)
//   - a to z (`event.key`, either case) and the thirteen Comet symbols: reported
//     as typed, a capital as a capital (the game matches the case; the symbols
//     are what the key gives, so a layout types them with or without Shift). Not reported with ctrl, meta or alt
//     held (shortcuts such as Ctrl+C are not Keystrokes and keep working);
//     Shift is fine (Caps Lock and Shift give capitals). Shift alone, a dead
//     key ("Dead") and every other key are reported as "Other", which the game
//     ignores (it is no Keystroke and no Typo).
//   - Enter: reported as "Enter" (Play again in the Round Summary; it does
//     nothing on a menu), unless a
//     button or link has the focus (then the browser's own activation runs and
//     "Other" is reported instead, so Enter on "Back to start" is not also
//     Play again). Escape: reported as "Escape" (the game leaves for the start
//     page, except on it).
//   - Space (without ctrl/meta/alt, with or without Shift): `preventDefault`, reported as "SpaceDown" on the
//     press (not on a repeat) and "SpaceUp" on release (a `keyup` listener, also
//     when the settings panel is open). The game holds a Speed-up while it is down.
//   - any other key (without ctrl/meta/alt) is reported as "Other": the game
//     ignores it, except that any key resumes a paused Round.
//   - `event.repeat` (a held key) is ignored; Tab's default is still
//     prevented while the key is held.
//   - window `blur` is reported as "Blur", `focus` as "Focus", and a
//     `mousedown` (capture phase, anywhere) as "Click:fx:fy", the place of the press
//     as fractions of the canvas from its left and from its top (the menus are
//     drawn on the canvas, and a press on a word does what typing it does). The game decides what
//     they mean (pause, and resume on the first key or click after Focus,
//     swallowing it); the shim has no state of its own. Like the key listener,
//     they live only while the canvas is attached.
//
// A held press that moves is reported as "Drag:fx:fy" (the same fractions) and
// its release as "Release": the Settings menu's effects bar follows a drag.
//
// The settings panel (local build only): while an element with
// `data-settings-panel` is in the document, no key (but Escape) and no press is reported and
// no default is prevented, so Tab, typing and clicking work as on any page.
// That covers the key or click that closes the panel, which is seen before the
// panel goes. Window `blur` and `focus` are still reported. Its button
// (`data-settings-toggle`) is left to the browser too: a press of it, and Enter
// or Space with it focused, open the panel and are not reported. Without these
// elements, as in the deployed build, none of this does anything. Escape is the
// one exception: with the panel open it is reported (the game closes its flag)
// and the panel's close button (`data-settings-close`) is pressed.
//
// Audio (static/src/js/audio.js): on every keydown that reaches the modifier
// check below, but Escape, the audio context is resumed if it is not running,
// and a letter key or Tab plays the key click first, before the callback into
// Haskell (not Escape, Enter or Space; not while the settings panel is open).
//
// Test hook: `TypeWizardKeys.stats` counts attaches, detaches, letters and
// Tabs sent (`sent`) and the other events sent (`events`).
(function () {
  if (window.TypeWizardKeys) return; // loaded twice in the dev build, see renderer.js
  "use strict";

  var WAIT_FRAMES = 120; // frames a canvas may take to be attached before the shim gives up
  var stats = { attached: 0, detached: 0, sent: 0, active: 0, events: 0 };

  function panelOpen() {
    return document.querySelector("[data-settings-panel]") !== null;
  }

  // The key click (audio.js): letters and Tab, before the callback into Haskell.
  function click() {
    if (window.TypeWizardAudio) window.TypeWizardAudio.keyClick();
  }

  function onPanelButton(target) {
    return !!(target && target.closest && target.closest("[data-settings-toggle]"));
  }

  function attach(canvas, callback) {
    var seen = false;
    var waited = 0;
    var done = false;
    var caps = null; // the Caps Lock state last reported (null: none yet)

    function detach() {
      if (done) return;
      done = true;
      window.removeEventListener("keydown", onKey, true);
      window.removeEventListener("keyup", onKeyUp, true);
      window.removeEventListener("blur", onBlur);
      window.removeEventListener("focus", onFocus);
      window.removeEventListener("mousedown", onMouse, true);
      window.removeEventListener("mousemove", onMove, true);
      window.removeEventListener("mouseup", onUp, true);
      stats.detached++;
      stats.active--;
    }

    // True while the canvas is in the document (or has not arrived yet, for
    // a moment: Reflex attaches it a little after building it).
    function alive() {
      if (canvas.isConnected) { seen = true; return true; }
      if (seen || ++waited > WAIT_FRAMES) { detach(); return false; }
      return true;
    }

    function onKey(e) {
      if (!alive()) return;
      if (!canvas.isConnected) return;
      if (panelOpen()) {
        // Escape closes the panel: the game hears it (it only closes its own
        // flag) and the panel's close button is pressed.
        if (e.key === "Escape" && !e.repeat) {
          stats.events++;
          callback("Escape");
          var close = document.querySelector("[data-settings-close]");
          if (close) close.click();
        }
        return;
      }
      if (onPanelButton(e.target) && (e.key === "Enter" || e.key === " ")) return;
      if (typeof e.getModifierState === "function") {
        var on = e.getModifierState("CapsLock");
        if (on !== caps) { caps = on; stats.events++; callback(on ? "CapsOn" : "CapsOff"); }
      }
      if (e.ctrlKey || e.metaKey || e.altKey) return;
      // Unlock the audio context on any key but Escape (spec section 2)
      if (e.key !== "Escape" && window.TypeWizardAudio) window.TypeWizardAudio.resume();
      if (e.key === "Tab") {
        e.preventDefault();
        if (e.repeat) return;
        click();
        stats.sent++;
        callback("Tab");
        return;
      }
      if (e.key === "/" || e.key === "'") e.preventDefault();
      if (e.key === " ") {
        // Space is a hold key (the Speed-up): down and up are reported, and the
        // page never scrolls or presses a focused button with it. Shift makes no
        // difference: it is often still down after a capital, and the first press
        // must speed up all the same
        e.preventDefault();
        if (e.repeat) return;
        stats.events++;
        callback("SpaceDown");
        return;
      }
      if (e.repeat) return;
      if (typeof e.key === "string" && e.key.length === 1 && /^[a-zA-Z!%()+,\-.\/:=?_]$/.test(e.key)) {
        if (/^[a-zA-Z]$/.test(e.key)) click();
        stats.sent++;
        callback(e.key);
        return;
      }
      stats.events++;
      if (e.key === "Escape") { callback("Escape"); return; }
      if (e.key === "Enter") {
        var a = document.activeElement;
        var onControl = a && (a.tagName === "BUTTON" || a.tagName === "A" || a.tagName === "INPUT");
        callback(onControl ? "Other" : "Enter");
        return;
      }
      // a printable key that is no letter or Comet symbol: a Typo in a Bomb Challenge
      callback(typeof e.key === "string" && e.key.length === 1 ? "Symbol" : "Other");
    }

    function onKeyUp(e) {
      if (e.key !== " " || !alive()) return;
      stats.events++;
      callback("SpaceUp");
    }

    function onBlur() { if (alive()) { stats.events++; callback("Blur"); } }
    function onFocus() { if (alive()) { stats.events++; callback("Focus"); } }
    // A press held and moved (the Settings menu's effects bar): "Drag:fx:fy" at
    // each move while the button that was pressed on the canvas is down, and
    // "Release" when it goes up. The game ignores both unless a bar is held.
    var held = false;
    function frac(e) {
      var r = canvas.getBoundingClientRect();
      if (!(r.width > 0 && r.height > 0)) return null;
      return ((e.clientX - r.left) / r.width).toFixed(5) + ":" + ((e.clientY - r.top) / r.height).toFixed(5);
    }
    function onMove(e) {
      if (!held || !alive() || panelOpen()) return;
      if (!(e.buttons & 1)) { held = false; stats.events++; callback("Release"); return; }
      var p = frac(e);
      if (p) { stats.events++; callback("Drag:" + p); }
    }
    function onUp() {
      if (!held || !alive()) return;
      held = false;
      stats.events++;
      callback("Release");
    }
    function onMouse(e) {
      if (!alive() || panelOpen() || onPanelButton(e.target)) return;
      held = true;
      stats.events++;
      // "Click:fx:fy": where the press was, as fractions of the canvas from its
      // left and from its top (the menus and the Menu control are drawn on the canvas)
      var r = canvas.getBoundingClientRect();
      if (r.width > 0 && r.height > 0) {
        callback("Click:" + ((e.clientX - r.left) / r.width).toFixed(5) + ":" + ((e.clientY - r.top) / r.height).toFixed(5));
      } else {
        callback("Click");
      }
    }

    // Capture phase, so nothing on the page can swallow the key first.
    window.addEventListener("keydown", onKey, true);
    window.addEventListener("keyup", onKeyUp, true);
    window.addEventListener("blur", onBlur);
    window.addEventListener("focus", onFocus);
    window.addEventListener("mousedown", onMouse, true);
    window.addEventListener("mousemove", onMove, true);
    window.addEventListener("mouseup", onUp, true);
    stats.attached++;
    stats.active++;

    // Detach promptly when the canvas leaves, even if no key is pressed.
    function poll() {
      if (done) return;
      if (alive()) requestAnimationFrame(poll);
    }
    requestAnimationFrame(poll);
  }

  window.TypeWizardKeys = { attach: attach, stats: stats };
})();
