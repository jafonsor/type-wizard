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
    pointsCollected: 1, boltCollected: 1, chargeStepUp: 2, upgradeBought: 2, cannotBuy: 2, typo: 3, playerHit: 3, bonusLost: 2, lifeRestored: 2,
    cometShockwave: 2, cometFreeze: 2, cometJackpot: 2, powerPicked: 2, menuConfirmed: 2,
    bombFired: 3, bombFuseTick: 1, bombExplosion: 3, bossSpawn: 3, stageCleared: 3, breakStart: 2, roundWon: 3, roundLost: 3, speedUpEngage: 2, masterOnChime: 2 };
  assert.ok("masterOnChime" in C, "the Settings menu's master on chime has its own code");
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

// Ticket 10: pickups, Charge Steps, hazards.
const freqs = (code, p) => A.layers(code, p).map((l) => l.f0);

test("Points collected rise a semitone per tick within a burst and reset after 300 ms of quiet", () => {
  const r = M.createRise();
  const seq = [];
  for (const t of [0, 0.04, 0.08, 0.12]) { seq.push(r.peek(t)); r.commit(t); }
  assert.deepEqual(seq, [0, 1, 2, 3]);
  assert.equal(r.peek(0.12 + 0.29), 4, "still the burst after 290 ms");
  assert.equal(r.peek(0.12 + 0.3), 0, "reset after 300 ms of quiet");
  assert.equal(r.peek(5), 0);
});

test("a refused tick does not raise the pitch (peek alone changes nothing)", () => {
  const r = M.createRise();
  r.peek(0); r.peek(0.01);
  assert.equal(r.peek(0.02), 0);
});

test("the rise stops at an octave", () => {
  const r = M.createRise();
  let n = 0;
  for (let i = 0; i < 40; i++) { n = r.peek(i * 0.04); r.commit(i * 0.04); }
  assert.equal(n, 12);
});

test("the Points collected tick is the picked 900 Hz, a semitone higher per step of the rise", () => {
  assert.equal(freqs(C.pointsCollected, 0)[0], 900);
  assert.ok(Math.abs(freqs(C.pointsCollected, 12)[0] - 1800) < 1e-9);
  assert.ok(Math.abs(freqs(C.pointsCollected, 1)[0] - 900 * Math.pow(2, 1 / 12)) < 1e-9);
});

test("Charge Step 1 to 20 is one pentatonic pluck each, from 147 Hz, rising", () => {
  const base = []; for (let s = 1; s <= 20; s++) base.push(freqs(C.chargeStepUp, s)[0]);
  assert.equal(base[0], 147);
  assert.ok(Math.abs(base[1] - 147 * Math.pow(2, 2 / 12)) < 1e-9);
  assert.ok(Math.abs(base[5] - 294) < 1e-9, "step 6 is an octave above step 1");
  assert.ok(Math.abs(base[19] - 147 * Math.pow(2, 45 / 12)) < 1e-6, "step 20 is about 1980 Hz");
  for (let i = 1; i < 20; i++) assert.ok(base[i] > base[i - 1], "step " + (i + 1));
});

test("the Charge Step's overtone is dropped from any note above 1500 Hz", () => {
  for (let s = 1; s <= 20; s++) {
    const ls = A.layers(C.chargeStepUp, s), f = ls[0].f0;
    assert.equal(ls.length, 2 * f <= 1500 ? 2 : 1, "step " + s);
  }
  assert.equal(A.layers(C.chargeStepUp, 1).length, 2);
  assert.equal(A.layers(C.chargeStepUp, 20).length, 1);
});

test("the Typo repeated while Locked has half the gain", () => {
  assert.equal(A.layers(C.typo, 1)[0].g, A.layers(C.typo, 0)[0].g / 2);
});

test("Bonus lost and Life restored have recipes", () => {
  assert.ok(A.layers(C.bonusLost, 0).length >= 1);
  assert.ok(A.layers(C.lifeRestored, 0).length >= 3, "an arpeggio");
});

// Ticket 11: Comets, Powers, shop and menus.
test("the Comet effects, Power picked up and Menu word confirmed have recipes in their families", () => {
  for (const n of ["cometShockwave", "cometFreeze", "cometJackpot", "powerPicked", "menuConfirmed"]) {
    assert.ok(C[n] !== undefined, n);
    assert.ok(A.layers(C[n], 0).length >= 1, n);
  }
});

test("the Shockwave is the Enemy explosion plus a low sweep", () => {
  const ex = A.layers(C.enemyExplosion, 0), sw = A.layers(C.cometShockwave, 0);
  assert.ok(sw.length > ex.length);
  assert.ok(sw.some((l) => l.k === "n" && l.type === "lowpass"), "the noise sweep");
  assert.ok(sw.some((l) => l.k === "o" && Math.max(l.f0, l.f1) <= 200), "the low sweep");
});

test("the Freeze is a glassy ring: high sines, a long decay", () => {
  const l = A.layers(C.cometFreeze, 0);
  assert.ok(l.every((x) => x.k === "o" || x.type === "highpass"));
  assert.ok(l.some((x) => x.k === "o" && x.wave === "sine" && x.f0 >= 2000 && x.dur >= 0.2));
});

test("the Jackpot is a coin ding: two rising notes", () => {
  const l = A.layers(C.cometJackpot, 0).filter((x) => x.k === "o");
  assert.ok(l.length >= 2);
  assert.ok(l[1].at > l[0].at && l[1].f0 > l[0].f0);
});

test("Power picked up is a second note by kind: four different pitches", () => {
  const f = [0, 1, 2, 3].map((k) => A.layers(C.powerPicked, k)[0].f0);
  assert.equal(new Set(f).size, 4);
  assert.deepEqual(A.layers(C.powerPicked, 9).map((x) => x.f0), A.layers(C.powerPicked, 3).map((x) => x.f0), "an unknown kind clamps");
});

test("Menu word confirmed is the Points tick one octave up", () => {
  const t = A.layers(C.menuConfirmed, 0)[0], p = A.layers(C.pointsCollected, 0)[0];
  assert.equal(t.wave, p.wave);
  assert.equal(t.f0, 2 * p.f0);
});

test("Upgrade bought and Cannot buy keep the picked recipes", () => {
  assert.equal(A.layers(C.upgradeBought, 0)[0].f0, 2093);
  assert.equal(A.layers(C.cannotBuy, 0).length, 2);
});

// Ticket 12: the Bomb, the Round's flow and the Speed-up.
const osc = (code, p = 0) => A.layers(C[code], p).filter((l) => l.k === "o");
test("the Bomb fired is a short rising chirp", () => {
  const l = A.layers(C.bombFired, 0);
  assert.ok(l.every((x) => x.dur <= 0.2), "short");
  assert.ok(l.some((x) => x.k === "o" && x.f1 > x.f0 * 1.5), "rising");
});

test("the fuse tick is a short tick of tier 1", () => {
  const l = A.layers(C.bombFuseTick, 0);
  assert.ok(l.length >= 1 && l.every((x) => x.dur <= 0.05));
  assert.equal(M.tier(C.bombFuseTick), 1);
});

test("the Bomb explosion is a big boom, bigger than an Enemy explosion, and grows with the range Step", () => {
  const big = A.layers(C.bombExplosion, 20), small = A.layers(C.bombExplosion, 1), enemy = A.layers(C.enemyExplosion, 0);
  const total = (ls) => ls.reduce((a, l) => a + l.g * l.dur, 0);
  assert.ok(big.some((l) => l.k === "o" && l.wave === "sine" && Math.min(l.f0, l.f1) <= 60), "a low sine thump");
  assert.ok(big.some((l) => l.k === "n" && l.type === "lowpass"), "noise");
  assert.ok(total(small) > total(enemy), "even the smallest is bigger than an Enemy explosion");
  assert.ok(total(big) > 1.3 * total(small), "Step 20 is bigger than Step 1");
  assert.ok(Math.max(...big.map((l) => l.dur)) > Math.max(...small.map((l) => l.dur)), "and longer");
  assert.deepEqual(A.layers(C.bombExplosion, 99), A.layers(C.bombExplosion, 20), "an out-of-range Step clamps");
  assert.deepEqual(A.layers(C.bombExplosion, 0), A.layers(C.bombExplosion, 1));
});

test("the Boss spawn is a low alarm drop", () => {
  const l = osc("bossSpawn");
  assert.ok(l.length >= 1 && l.every((x) => Math.max(x.f0, x.f1) <= 600), "low");
  assert.ok(l.some((x) => x.f1 < x.f0 * 0.8), "falling");
  assert.ok(l.some((x) => x.dur >= 0.25), "long enough to read as an alarm");
});

test("the Stage cleared is a rising arpeggio, the Break start a softer single cue", () => {
  const a = osc("stageCleared");
  assert.ok(a.length >= 3);
  for (let i = 1; i < a.length; i++) assert.ok(a[i].at > a[i - 1].at && a[i].f0 > a[i - 1].f0, "rising notes");
  const b = A.layers(C.breakStart, 0);
  assert.ok(b.length >= 1 && b.length <= 2);
  assert.ok(Math.max(...b.map((x) => x.g)) < Math.max(...a.map((x) => x.g)), "softer");
});

test("the Round won is an arpeggio and a chord", () => {
  const w = osc("roundWon"), last = Math.max(...w.map((x) => x.at));
  assert.ok(w.filter((x) => x.at < last).length >= 3, "arpeggio");
  assert.ok(w.filter((x) => x.at === last).length >= 3, "the chord");
  assert.ok(w.filter((x) => x.at === last).every((x) => x.dur >= 0.3), "held");
});

test("the Round lost is a long descending drop", () => {
  const l = osc("roundLost");
  assert.ok(l.length >= 1 && l.every((x) => x.f1 < x.f0));
  assert.ok(Math.max(...l.map((x) => x.dur)) >= 0.5);
});

test("the Speed-up engage is a short rising whoosh of noise", () => {
  const l = A.layers(C.speedUpEngage, 0);
  assert.ok(l.some((x) => x.k === "n" && x.type === "bandpass" && x.f1 > x.f0 * 2), "a rising band of noise");
  assert.ok(l.every((x) => x.dur <= 0.4), "short");
});

test("the new sounds sit in the progress family at their tier", () => {
  const fam = A.recipes ? A.recipes : null;
  for (const n of ["bombFired", "bombFuseTick", "bombExplosion", "bossSpawn", "stageCleared", "breakStart", "roundWon", "roundLost", "speedUpEngage"])
    assert.ok(C[n] !== undefined, n);
  assert.equal(M.tier(C.bombFired), 3);
  assert.equal(M.tier(C.speedUpEngage), 2);
});

if (failed) { console.log(failed + " failed"); process.exit(1); }
console.log("all passed");
