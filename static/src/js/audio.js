// The sound of the game (.scratch/sound/spec.md, sections 2 and 3).
//
// Everything is synthesised with Web Audio; no file ships. One AudioContext,
// created lazily, with a master gain and one DynamicsCompressor (a safety
// limiter) before the speakers, and one shared noise buffer. A sound is a
// recipe: a list of layers, an oscillator (`osc`) or filtered noise (`noise`),
// each with a 2 ms linear attack, an exponential decay of time constant
// dur / 4, and a source stopped at 1.5 * dur.
//
//   TypeWizardAudio.play(code, param, delay)       a sound by its code (the
//       order of CODES below is the order of Frontend.Audio's `Code`); `param`
//       is the modulation value (the Bonus-derived p of the Shot fired, the
//       Step of a Charge step up, 0 otherwise), `delay` seconds from now
//   TypeWizardAudio.keyClick()                     the key click (keys.js)
//   TypeWizardAudio.resume()                       unlocks the context (keys.js,
//       on every keydown; creates it on the first)
//   TypeWizardAudio.configure(master, step, typing) the Settings: master on or
//       off, the effects step 0..10, the key-press sound on or off
//   TypeWizardAudio.stats                          calls per code, unknown codes
//
// Every failure is swallowed: a sound must never throw into the game.
(function () {
  if (window.TypeWizardAudio) return; // loaded twice in the dev build, see renderer.js
  "use strict";

  // Family gains on the master bus (spec section 5), starting values.
  var FAM = { key: 0.5, combat: 1.0, pickups: 0.6, hazards: 1.0, progress: 0.9, shop: 0.9, menus: 0.5 };

  var settings = { master: true, step: 10, typing: true };
  var stats = { calls: {}, unknown: 0 };
  var ctx = null, master = null, noiseBuf = null;

  // Layer constructors: osc(wave, f0, f1, dur, gain, at), noise(filter, f0, f1, q, dur, gain, at).
  function osc(wave, f0, f1, dur, g, at) { return { k: "o", wave: wave, f0: f0, f1: f1, dur: dur, g: g, at: at || 0 }; }
  function noise(type, f0, f1, q, dur, g, at) { return { k: "n", type: type, f0: f0, f1: f1, q: q, dur: dur, g: g, at: at || 0 }; }

  var PENT = [0, 2, 4, 7, 9];

  // Each recipe: [name, family, jitter, layers(param)]. The index is the code.
  var CODES = [
    ["keyPress", "key", 0.08, function () { return [noise("bandpass", 2500, 2500, 4, 0.02, 0.6), osc("triangle", 1200, 600, 0.015, 0.3)]; }],
    ["shotFired", "combat", 0.02, function (p) { return [osc("square", 600 + 900 * p, 140, 0.09, 0.22), osc("sine", 300 + 400 * p, 100, 0.09, 0.3)]; }],
    ["impactOrdinary", "combat", 0.05, function () { return [osc("square", 1000, 400, 0.035, 0.22), noise("bandpass", 1500, 600, 2, 0.04, 0.4)]; }],
    ["impactArmour", "combat", 0.04, function () { return [osc("sine", 1400, 1350, 0.18, 0.4), noise("highpass", 3500, 3500, 0.7, 0.03, 0.5)]; }],
    ["impactComet", "combat", 0.05, function () { return [noise("bandpass", 3000, 800, 1.5, 0.12, 0.5), osc("sine", 700, 350, 0.05, 0.3)]; }],
    ["impactBolt", "combat", 0.03, function () { return [osc("triangle", 2100, 2000, 0.12, 0.4), noise("highpass", 5000, 5000, 0.7, 0.02, 0.3)]; }],
    ["impactPower", "combat", 0.03, function () { return [osc("sine", 880, 880, 0.07, 0.3), osc("sine", 1175, 1175, 0.07, 0.3, 0.05), osc("sine", 1480, 1480, 0.12, 0.3, 0.1)]; }],
    ["enemyExplosion", "combat", 0.05, function () { return [noise("lowpass", 2500, 200, 0.7, 0.35, 0.7)]; }],
    ["pointsCollected", "pickups", 0.10, function () { return [osc("triangle", 900, 900, 0.025, 0.35)]; }],
    ["boltCollected", "pickups", 0.02, function () { return [osc("triangle", 988, 988, 0.06, 0.4), osc("triangle", 1319, 1319, 0.12, 0.4, 0.06)]; }],
    ["chargeStepUp", "progress", 0, function (i) {
      i = Math.max(0, Math.min(19, Math.round(i)));
      var f = 147 * Math.pow(2, (PENT[i % 5] + 12 * Math.floor(i / 5)) / 12);
      var ls = [osc("sine", f, f, 0.1, 0.4)];
      if (2 * f <= 1500) ls.push(osc("triangle", 2 * f, 2 * f, 0.06, 0.12));
      return ls;
    }],
    ["upgradeBought", "shop", 0, function () { return [osc("sine", 2093, 2093, 0.25, 0.35), osc("sine", 3136, 3136, 0.2, 0.2), noise("highpass", 6000, 6000, 0.7, 0.03, 0.3)]; }],
    ["cannotBuy", "shop", 0.02, function () { return [osc("square", 110, 110, 0.07, 0.25), osc("square", 110, 110, 0.09, 0.25, 0.1)]; }],
    ["typo", "hazards", 0.04, function () { return [osc("sawtooth", 140, 120, 0.08, 0.3)]; }],
    ["playerHit", "hazards", 0.03, function () { return [osc("sawtooth", 400, 100, 0.3, 0.3), noise("bandpass", 1000, 300, 1, 0.15, 0.3)]; }]
  ];

  function ensure() {
    if (ctx) return true;
    var AC = window.AudioContext || window.webkitAudioContext;
    if (!AC) return false;
    ctx = new AC({ latencyHint: "interactive" });
    master = ctx.createGain();
    applyMaster();
    var comp = ctx.createDynamicsCompressor();
    master.connect(comp);
    comp.connect(ctx.destination);
    noiseBuf = ctx.createBuffer(1, ctx.sampleRate * 2, ctx.sampleRate);
    var d = noiseBuf.getChannelData(0);
    for (var i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1;
    return true;
  }

  // Volume changes are scheduled, never `param.value` mid-note.
  function applyMaster() {
    if (!master) return;
    var v = settings.master ? settings.step / 10 : 0;
    var t = ctx.currentTime;
    master.gain.cancelScheduledValues(t);
    master.gain.setTargetAtTime(v, t, 0.01);
  }

  function layer(L, t0, jp, jg, famGain, gainScale) {
    var t = t0 + L.at, a = 0.002, end = t + a + L.dur * 1.5;
    var g = ctx.createGain();
    g.gain.setValueAtTime(0, t);
    g.gain.linearRampToValueAtTime(L.g * jg * famGain * gainScale, t + a);
    g.gain.setTargetAtTime(0, t + a, L.dur / 4);
    var src;
    if (L.k === "o") {
      src = ctx.createOscillator();
      src.type = L.wave;
      src.frequency.setValueAtTime(L.f0 * jp, t);
      if (L.f1 !== L.f0) src.frequency.exponentialRampToValueAtTime(L.f1 * jp, t + L.dur);
      src.connect(g);
    } else {
      src = ctx.createBufferSource();
      src.buffer = noiseBuf;
      var f = ctx.createBiquadFilter();
      f.type = L.type;
      f.Q.value = L.q || 0.7;
      f.frequency.setValueAtTime(L.f0 * jp, t);
      if (L.f1 !== L.f0) f.frequency.exponentialRampToValueAtTime(L.f1 * jp, t + L.dur);
      src.connect(f);
      f.connect(g);
    }
    g.connect(master);
    if (L.k === "n") src.start(t, Math.random() * 1.5); else src.start(t);
    src.stop(end);
  }

  function voice(code, param, delay, gainScale) {
    var r = CODES[code];
    if (!ensure()) return;
    var jit = r[2];
    var jp = 1 + (jit > 0 ? (Math.random() - 0.5) * 2 * jit : 0);
    var jg = 1 + (jit > 0 ? (Math.random() - 0.5) * 0.3 : 0);
    var t0 = ctx.currentTime + Math.max(0, delay || 0);
    var layers = r[3](param || 0);
    for (var i = 0; i < layers.length; i++) layer(layers[i], t0, jp, jg, FAM[r[1]], gainScale);
  }

  function count(code) { stats.calls[code] = (stats.calls[code] || 0) + 1; }

  function play(code, param, delay) {
    try {
      if (typeof code !== "number" || !CODES[code]) { stats.unknown++; return; }
      count(code);
      voice(code, param, delay, 1);
    } catch (e) { /* never into the game */ }
  }

  function keyClick() {
    try {
      if (!settings.typing) return;
      count(0);
      voice(0, 0, 0, 1);
    } catch (e) { /* never into the game */ }
  }

  function resume() {
    try {
      if (!ensure()) return;
      if (ctx.state !== "running") {
        var p = ctx.resume();
        if (p && p.catch) p.catch(function () {});
      }
    } catch (e) { /* never into the game */ }
  }

  function configure(masterOn, step, typing) {
    try {
      settings.master = !!masterOn;
      settings.step = Math.max(0, Math.min(10, Math.round(+step)));
      settings.typing = !!typing;
      applyMaster();
    } catch (e) { /* never into the game */ }
  }

  window.TypeWizardAudio = {
    play: play,
    keyClick: keyClick,
    resume: resume,
    configure: configure,
    stats: stats,
    codes: CODES.map(function (r) { return r[0]; })
  };
})();
