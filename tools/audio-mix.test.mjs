// Pure tests of the sound mix (ticket 09, spec "Sound" section 5): tiers, the voice cap,
// the per-code gap, the explosion and Impact burst, the gains, the blur and mute gates.
// `node tools/audio-mix.test.mjs` (no browser, no AudioContext: audio.js is loaded with a stub window).
import assert from "node:assert/strict";

const handlers = {};
globalThis.window = { addEventListener: (n, f) => { handlers[n] = f; } };
globalThis.document = { hidden: false };
await import("../static/src/js/audio.js");
const A = window.TypeWizardAudio, M = A.mix;
const C = Object.fromEntries(A.codes.map((n, i) => [n, i]));
let failed = 0;
const test = (name, f) => { try { f(); console.log("ok   " + name); } catch (e) { failed++; console.log("FAIL " + name + "\n  " + e.message); } };

test("every code has a tier, the key click none", () => {
  assert.equal(M.tier(C.keyPress), null);
  const want = { shotFired: 2, impactOrdinary: 2, impactArmour: 2, impactComet: 2, impactBolt: 2, impactPower: 2, enemyExplosion: 2,
    pointsCollected: 1, boltCollected: 1, chargeStepUp: 2, upgradeBought: 2, cannotBuy: 2, typo: 3, playerHit: 3 };
  for (const n of A.codes) if (n !== "keyPress") assert.equal(M.tier(C[n]), want[n], n);
});

// Distinct codes of one tier, to test the cap without the per-code gap.
const t1 = [C.pointsCollected, C.boltCollected];
function filled(cap, code, n) { // n voices of `code`, 0.05 s apart, each 10 s long
  const m = M.create(cap);
  for (let i = 0; i < n; i++) assert.equal(m.request(code, i * 0.05, 10, 0, { i }).play, true);
  return m;
}

test("a full mix cuts the oldest sound of the lowest tier for a tier 3 sound", () => {
  const m = M.create(3);
  m.request(C.shotFired, 0, 10, 0, "s");       // tier 2, oldest
  m.request(C.pointsCollected, 0.1, 10, 0, "p1"); // tier 1
  m.request(C.pointsCollected, 0.2, 10, 0, "p2"); // tier 1, newer
  const r = m.request(C.typo, 0.3, 10, 0.3, "t");
  assert.equal(r.play, true);
  assert.deepEqual(r.cut, ["p1"]);
});

test("a tier 3 sound is never refused, even when all are tier 3", () => {
  const m = filled(3, C.playerHit, 3);
  const r = m.request(C.typo, 1, 10, 1, "t");
  assert.equal(r.play, true);
  assert.equal(r.cut.length, 1);
  assert.equal(r.cut[0].i, 0);
});

test("a sound of a lower tier than every live one is refused when full", () => {
  const m = filled(3, C.shotFired, 3);
  const r = m.request(C.pointsCollected, 1, 10, 1, "p");
  assert.equal(r.play, false);
});

test("a tier 2 sound cuts a tier 1 sound when full; equal tiers cut the oldest", () => {
  const m = M.create(2);
  m.request(C.pointsCollected, 0, 10, 0, "a");
  m.request(C.boltCollected, 0.1, 10, 0.1, "b");
  assert.deepEqual(m.request(C.shotFired, 0.2, 10, 0.2, "c").cut, ["a"]);
  const r = m.request(C.boltCollected, 1, 10, 1, "d"); // tier 1 against {b tier 1, c tier 2}
  assert.deepEqual(r.cut, ["b"]);
});

test("a sound that has ended no longer counts", () => {
  const m = M.create(1);
  m.request(C.shotFired, 0, 0.5, 0, "a");
  const r = m.request(C.impactOrdinary, 1, 0.5, 1, "b");
  assert.equal(r.play, true);
  assert.deepEqual(r.cut, []);
});

test("the key click is outside the cap and is never cut or refused", () => {
  const m = filled(2, C.shotFired, 2);
  const r = m.request(C.keyPress, 1, 1, 1, "k");
  assert.equal(r.play, true);
  assert.deepEqual(r.cut, []);
  // and it does not take a place: a tier 3 sound still cuts a tier 2, not the click
  assert.equal(m.request(C.typo, 1.1, 1, 1.1, "t").cut.length, 1);
});

test("a code plays at most once per 40 ms; the key click is exempt", () => {
  const m = M.create(24);
  assert.equal(m.request(C.typo, 1, 0.1, 1, 1).play, true);
  assert.equal(m.request(C.typo, 1.039, 0.1, 1, 2).play, false);
  assert.equal(m.request(C.typo, 1.04, 0.1, 1, 3).play, true);
  assert.equal(m.request(C.playerHit, 1.01, 0.1, 1, 4).play, true);
  assert.equal(m.request(C.keyPress, 2, 0.1, 2, 5).play, true);
  assert.equal(m.request(C.keyPress, 2.001, 0.1, 2, 6).play, true);
});

test("the 2nd explosion in 100 ms plays at 70%, the 3rd at 50%, later ones are dropped", () => {
  const m = M.create(24);
  const g = (t) => m.request(C.enemyExplosion, t, 0.1, 0, { t });
  assert.equal(g(0).gain, 1);
  assert.equal(g(0.04).gain, 0.7);
  assert.equal(g(0.08).gain, 0.5);
  assert.equal(g(0.12).gain, 1); // a new window
  assert.equal(g(0.3).gain, 1);
});

test("Impacts of different kinds share a window; an Impact and an explosion of one Kill do not", () => {
  const m = M.create(24);
  assert.equal(m.request(C.impactOrdinary, 0, 0.1, 0, 1).gain, 1);
  assert.equal(m.request(C.enemyExplosion, 0, 0.1, 0, 2).gain, 1);
  assert.equal(m.request(C.impactComet, 0.05, 0.1, 0, 3).gain, 0.7);
  assert.equal(m.request(C.impactBolt, 0.09, 0.1, 0, 4).gain, 0.5);
  assert.equal(m.request(C.impactPower, 0.095, 0.1, 0, 5).play, false);
});

test("a Shockwave of twelve Kills never holds more than the cap and keeps tier 3 sounds", () => {
  const m = M.create(24);
  let live = 0, refused = 0;
  for (let k = 0; k < 12; k++) for (const c of [C.shotFired, C.impactOrdinary, C.enemyExplosion]) {
    const r = m.request(c, 0.12 + k * 0.001, 0.4, 0, { k, c });
    if (!r.play) refused++;
  }
  assert.ok(refused >= 24, "refused " + refused);
  assert.equal(m.request(C.typo, 0.2, 0.1, 0.2, "t").play, true);
  assert.ok(m.live(0.2) <= 24);
});

test("the master gain is the effects step in tenths, 0 when off; family gains as listed", () => {
  assert.equal(M.masterGain(true, 10), 1);
  assert.equal(M.masterGain(true, 3), 0.3);
  assert.equal(M.masterGain(true, 0), 0);
  assert.equal(M.masterGain(false, 10), 0);
  assert.equal(M.masterGain(true, 99), 1);
  assert.deepEqual(M.FAM, { key: 0.5, combat: 1.0, pickups: 0.6, hazards: 1.0, progress: 0.9, shop: 0.9, menus: 0.5 });
});

test("play calls are ignored while blurred or hidden, and count as dropped", () => {
  const before = A.stats.calls[C.typo] || 0;
  handlers.blur();
  A.play(C.typo, 0, 0);
  assert.equal(A.stats.dropped.blur, 1);
  handlers.focus();
  A.play(C.typo, 0, 0);
  assert.equal(A.stats.dropped.blur, 1);
  document.hidden = true;
  A.play(C.typo, 0, 0);
  assert.equal(A.stats.dropped.blur, 2);
  document.hidden = false;
  assert.ok((A.stats.calls[C.typo] || 0) >= before + 3);
});

test("no key click while muted (a paused Round, a Speed-up)", () => {
  A.setClickMuted(true);
  const c0 = A.stats.calls[C.keyPress] || 0;
  A.keyClick();
  assert.equal(A.stats.calls[C.keyPress] || 0, c0);
  assert.equal(A.stats.dropped.muted, 1);
  A.setClickMuted(false);
  A.keyClick();
  assert.equal(A.stats.calls[C.keyPress], c0 + 1);
});

if (failed) { console.log(failed + " failed"); process.exit(1); }
console.log("all passed");
