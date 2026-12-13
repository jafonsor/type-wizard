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
//   TypeWizardAudio.setClickMuted(bool)            no key click while true (a paused
//       Round, a Speed-up; Haskell tells it on every change)
//   TypeWizardAudio.setRush(bool)                  the Speed-up's looping whoosh (a fast ship), while true
//       (Haskell tells it on every change of `speedUp`); not a CODE: it has no tier, gap or voice
//   TypeWizardAudio.stats                          calls per code, unknown codes, played,
//       dropped by reason (blur, muted, gap, burst, cap)
//   TypeWizardAudio.mix                            the pure mix (tiers, voice cap, gap,
//       burst), tested by tools/audio-mix.test.mjs
//
// Every failure is swallowed: a sound must never throw into the game.
(function () {
  if (window.TypeWizardAudio) return; // loaded twice in the dev build, see renderer.js
  "use strict";

  // Family gains on the master bus (spec section 5), starting values.
  var FAM = { key: 0.5, combat: 1.0, pickups: 0.6, hazards: 1.0, progress: 0.9, shop: 0.9, menus: 0.5 };

  var VOICE_CAP = 24;      // live sounds (one per event, not per layer), to measure later
  var GAP = 0.04;          // minimum seconds between two plays of one code
  var BURST_WINDOW = 0.1;  // seconds: the 2nd explosion or Impact in it plays at 70%, the 3rd at 50%
  var BURST_GAIN = [1, 0.7, 0.5]; // later ones are dropped
  var CUT_FADE = 0.01;     // seconds: the fade of a sound cut for a better one

  var settings = { master: true, step: 10, typing: true };
  var stats = { calls: {}, unknown: 0, played: 0, dropped: {} };
  var ctx = null, master = null, noiseBuf = null;
  var blurred = false, clickMuted = false, rushWanted = false, rush = null;

  // Layer constructors: osc(wave, f0, f1, dur, gain, at), noise(filter, f0, f1, q, dur, gain, at).
  function osc(wave, f0, f1, dur, g, at) { return { k: "o", wave: wave, f0: f0, f1: f1, dur: dur, g: g, at: at || 0 }; }
  function noise(type, f0, f1, q, dur, g, at) { return { k: "n", type: type, f0: f0, f1: f1, q: q, dur: dur, g: g, at: at || 0 }; }

  var PENT = [0, 2, 4, 7, 9];
  var POWER_NOTES = [1568, 1760, 1976, 2349]; // G6 A6 B6 D7

  // Each recipe: [name, family, tier, jitter, layers(param)]. The index is the code.
  // The tier (spec section 5): 3 always plays, 2 normal, 1 first to go; 0 is the key click, outside the tiers.
  var CODES = [
    ["keyPress", "key", 0, 0.08, function () { return [noise("bandpass", 2500, 2500, 4, 0.02, 0.6), osc("triangle", 1200, 600, 0.015, 0.3)]; }],
    ["shotFired", "combat", 2, 0.02, function (p) { return [osc("square", 600 + 900 * p, 140, 0.09, 0.22), osc("sine", 300 + 400 * p, 100, 0.09, 0.3)]; }],
    ["impactOrdinary", "combat", 2, 0.05, function () { return [osc("square", 1000, 400, 0.035, 0.22), noise("bandpass", 1500, 600, 2, 0.04, 0.4)]; }],
    ["impactArmour", "combat", 2, 0.04, function () { return [osc("sine", 1400, 1350, 0.18, 0.4), noise("highpass", 3500, 3500, 0.7, 0.03, 0.5)]; }],
    ["impactComet", "combat", 2, 0.05, function () { return [noise("bandpass", 3000, 800, 1.5, 0.12, 0.5), osc("sine", 700, 350, 0.05, 0.3)]; }],
    ["impactBolt", "combat", 2, 0.03, function () { return [osc("triangle", 2100, 2000, 0.12, 0.4), noise("highpass", 5000, 5000, 0.7, 0.02, 0.3)]; }],
    ["impactPower", "combat", 2, 0.03, function () { return [osc("sine", 880, 880, 0.07, 0.3), osc("sine", 1175, 1175, 0.07, 0.3, 0.05), osc("sine", 1480, 1480, 0.12, 0.3, 0.1)]; }],
    ["enemyExplosion", "combat", 2, 0.05, function () { return [noise("lowpass", 2500, 200, 0.7, 0.35, 0.7)]; }],
    // param: the semitones of the rise within a burst (createRise), 0 to 12
    ["pointsCollected", "pickups", 1, 0.10, function (n) { var f = 900 * Math.pow(2, (n || 0) / 12); return [osc("triangle", f, f, 0.025, 0.35)]; }],
    ["boltCollected", "pickups", 1, 0.02, function () { return [osc("triangle", 988, 988, 0.06, 0.4), osc("triangle", 1319, 1319, 0.12, 0.4, 0.06)]; }],
    // param: the Charge Step, 1 to 20 (or the Bomb Challenge's range Step)
    ["chargeStepUp", "progress", 2, 0, function (step) {
      var i = Math.max(0, Math.min(19, Math.round(step) - 1));
      var f = 147 * Math.pow(2, (PENT[i % 5] + 12 * Math.floor(i / 5)) / 12);
      var ls = [osc("sine", f, f, 0.1, 0.4)];
      if (2 * f <= 1500) ls.push(osc("triangle", 2 * f, 2 * f, 0.06, 0.12));
      return ls;
    }],
    ["upgradeBought", "shop", 2, 0, function () { return [osc("sine", 2093, 2093, 0.25, 0.35), osc("sine", 3136, 3136, 0.2, 0.2), noise("highpass", 6000, 6000, 0.7, 0.03, 0.3)]; }],
    ["cannotBuy", "shop", 2, 0.02, function () { return [osc("square", 110, 110, 0.07, 0.25), osc("square", 110, 110, 0.09, 0.25, 0.1)]; }],
    // param 1: a further wrong letter while Locked, at half gain
    ["typo", "hazards", 3, 0.04, function (again) { return [osc("sawtooth", 140, 120, 0.08, again ? 0.15 : 0.3)]; }],
    ["playerHit", "hazards", 3, 0.03, function () { return [osc("sawtooth", 400, 100, 0.3, 0.3), noise("bandpass", 1000, 300, 1, 0.15, 0.3)]; }],
    // new (spec section 3, first draft): a short falling slide under the Typo buzz
    ["bonusLost", "hazards", 2, 0.03, function () { return [osc("sine", 520, 130, 0.16, 0.3), osc("triangle", 260, 65, 0.16, 0.2)]; }],
    // new: an upward arpeggio, C5 E5 G5 C6
    ["lifeRestored", "progress", 2, 0.01, function () {
      return [osc("triangle", 523, 523, 0.09, 0.3), osc("triangle", 659, 659, 0.09, 0.3, 0.07),
        osc("triangle", 784, 784, 0.09, 0.3, 0.14), osc("triangle", 1047, 1047, 0.2, 0.3, 0.21)];
    }],
    // new: the Enemy explosion plus a low sweep
    ["cometShockwave", "progress", 2, 0.05, function () { return [noise("lowpass", 2500, 200, 0.7, 0.35, 0.7), osc("sine", 160, 45, 0.3, 0.5)]; }],
    // new: a glassy ring, high sines with a long decay and a bright click
    ["cometFreeze", "progress", 2, 0.03, function () { return [osc("sine", 2637, 2637, 0.35, 0.3), osc("sine", 3951, 3951, 0.3, 0.18, 0.02), noise("highpass", 7000, 7000, 0.7, 0.02, 0.2)]; }],
    // new: a coin ding, two rising notes
    ["cometJackpot", "progress", 2, 0.02, function () { return [osc("triangle", 1319, 1319, 0.06, 0.35), osc("triangle", 1760, 1760, 0.22, 0.35, 0.07)]; }],
    // new: the note after the Power's trill, by kind (param 0 Restore, 1 double Points, 2 Freeze, 3 Push back)
    ["powerPicked", "progress", 2, 0.02, function (kind) {
      var f = POWER_NOTES[Math.max(0, Math.min(3, Math.round(kind)))];
      return [osc("sine", f, f, 0.16, 0.3), osc("triangle", 2 * f, 2 * f, 0.08, 0.1)];
    }],
    // new: the Points tick one octave up
    ["menuConfirmed", "menus", 2, 0.10, function () { return [osc("triangle", 1800, 1800, 0.025, 0.35)]; }],
    // new: a short rising chirp
    ["bombFired", "progress", 3, 0.03, function () { return [osc("square", 300, 1100, 0.12, 0.22), osc("sine", 450, 1500, 0.12, 0.25)]; }],
    // new: a tick, the fuse's, a little lower and softer than the Points tick
    ["bombFuseTick", "progress", 1, 0.06, function () { return [osc("square", 1400, 1400, 0.02, 0.18), noise("bandpass", 3000, 3000, 3, 0.015, 0.25)]; }],
    // new: the big boom (explosion variant B), scaled by the range Step, 1 to 20 (param)
    ["bombExplosion", "progress", 3, 0.04, function (step) {
      var t = (Math.max(1, Math.min(20, Math.round(step) || 1)) - 1) / 19;
      return [osc("sine", 150 - 40 * t, 35, 0.45 + 0.45 * t, 0.7 + 0.3 * t),
        noise("lowpass", 1800 + 1200 * t, 250, 0.7, 0.3 + 0.3 * t, 0.5 + 0.3 * t),
        noise("lowpass", 600, 100, 0.7, 0.2 + 0.25 * t, 0.4 + 0.2 * t, 0.05)];
    }],
    // new: an upward arpeggio (C major)
    ["stageCleared", "progress", 3, 0.01, function () {
      return [osc("triangle", 523, 523, 0.1, 0.3), osc("triangle", 659, 659, 0.1, 0.3, 0.08),
        osc("triangle", 784, 784, 0.1, 0.3, 0.16), osc("triangle", 1047, 1047, 0.3, 0.3, 0.24)];
    }],
    // new: one soft note under the arpeggio
    ["breakStart", "progress", 2, 0.01, function () { return [osc("sine", 262, 262, 0.35, 0.18)]; }],
    // new: an arpeggio into a held chord
    ["roundWon", "progress", 3, 0.01, function () {
      return [osc("triangle", 523, 523, 0.12, 0.3), osc("triangle", 659, 659, 0.12, 0.3, 0.1),
        osc("triangle", 784, 784, 0.12, 0.3, 0.2), osc("triangle", 1047, 1047, 0.12, 0.3, 0.3),
        osc("triangle", 523, 523, 0.7, 0.25, 0.4), osc("triangle", 659, 659, 0.7, 0.25, 0.4),
        osc("triangle", 784, 784, 0.7, 0.25, 0.4), osc("sine", 1047, 1047, 0.7, 0.2, 0.4)];
    }],
    // new: a long descending drop
    ["roundLost", "progress", 3, 0.02, function () { return [osc("sawtooth", 440, 70, 0.9, 0.3), osc("sine", 330, 55, 0.9, 0.4)]; }],
    // new: a short rising whoosh
    ["speedUpEngage", "progress", 2, 0.04, function () { return [noise("bandpass", 400, 3500, 1.2, 0.25, 0.5), osc("sine", 250, 800, 0.2, 0.15)]; }],
    // the Settings menu's master on chime (feedback, not a game event): the Bolt collected recipe at tier 2, so the mix does not drop it first
    ["masterOnChime", "menus", 2, 0.02, function () { return [osc("triangle", 988, 988, 0.06, 0.4), osc("triangle", 1319, 1319, 0.12, 0.4, 0.06)]; }]
  ];


  // The mix, pure (no AudioContext; times in seconds on one clock). `request` decides whether
  // a sound plays, at what gain, and which live sounds it cuts; the caller makes the cut.
  var BURST_GROUP = { 2: "impact", 3: "impact", 4: "impact", 5: "impact", 6: "impact", 7: "explosion" };

  // The Points collected rise: a semitone higher per tick within a burst, back to the base
  // after 300 ms of quiet, up to an octave. `peek` says the semitone a tick at time t would
  // have; `commit` makes it count (a tick the mix refuses does not raise the next).
  var RISE_QUIET = 0.3, RISE_MAX = 12;
  function createRise() {
    var last = null, n = -1;
    function peek(t) { return last !== null && Math.abs(t - last) < RISE_QUIET - 1e-9 ? Math.min(RISE_MAX, n + 1) : 0; }
    return { peek: peek, commit: function (t) { n = peek(t); last = t; } };
  }
  var pointsRise = createRise();

  function tierOf(code) { var t = CODES[code][2]; return t === 0 ? null : t; }

  function masterGain(on, step) { return on ? Math.max(0, Math.min(10, Math.round(+step))) / 10 : 0; }

  function createMix(cap) {
    var voices = [];   // {code, tier, start, end, handle}, oldest first
    var last = {};     // code -> scheduled starts, recent
    var bursts = {};   // group -> {start, n}: the window open since its first play, and the plays admitted in it
    function live(now) { return voices.filter(function (v) { return v.end > now; }); }
    function near(list, t, w) { return (list || []).filter(function (s) { return Math.abs(t - s) < w; }); }
    function request(code, t, dur, now, handle) {
      var tier = tierOf(code);
      if (tier === null) return { play: true, gain: 1, cut: [] }; // the key click: never limited
      if (near(last[code], t, GAP - 1e-9).length) return { play: false, reason: "gap" };
      var g = BURST_GROUP[code], gain = 1;
      if (g) {
        var b = bursts[g];
        var inWin = b && t >= b.start && t < b.start + BURST_WINDOW;
        var n = inWin ? b.n : 0;
        if (n >= BURST_GAIN.length) return { play: false, reason: "burst" };
        gain = BURST_GAIN[n];
      }
      var vs = live(now), cut = [];
      if (vs.length >= cap) {
        var low = Math.min.apply(null, vs.map(function (v) { return v.tier; }));
        if (low > tier) return { play: false, reason: "cap" };
        var v = vs.filter(function (x) { return x.tier === low; })[0]; // oldest of the lowest tier
        cut.push(v.handle);
        vs = vs.filter(function (x) { return x !== v; });
      }
      vs.push({ code: code, tier: tier, start: t, end: t + dur, handle: handle });
      voices = vs;
      (last[code] = near(last[code], t, 1).concat([t]));
      if (g) bursts[g] = inWin ? { start: b.start, n: n + 1 } : { start: t, n: 1 };
      return { play: true, gain: gain, cut: cut };
    }
    return { request: request, live: function (now) { return live(now).length; } };
  }
  var POINTS_CODE = CODES.map(function (r) { return r[0]; }).indexOf("pointsCollected");
  var theMix = createMix(VOICE_CAP);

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
    var v = masterGain(settings.master, settings.step);
    var t = ctx.currentTime;
    master.gain.cancelScheduledValues(t);
    master.gain.setTargetAtTime(v, t, 0.01);
  }

  function layer(L, t0, jp, jg, famGain, gainScale, handle) {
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
    handle.push({ g: g, src: src });
  }

  // A sound that is cut fades out in CUT_FADE seconds, then its sources stop.
  function cutHandle(handle) {
    var t = ctx.currentTime;
    handle.forEach(function (n) {
      try {
        n.g.gain.cancelScheduledValues(t);
        n.g.gain.setValueAtTime(n.g.gain.value, t);
        n.g.gain.linearRampToValueAtTime(0, t + CUT_FADE);
        n.src.stop(t + CUT_FADE + 0.005);
      } catch (e) { /* already stopped */ }
    });
  }

  function now() { return ctx ? ctx.currentTime : performance.now() / 1000; }

  function voice(code, param, delay, gainScale) {
    var r = CODES[code];
    if (!ensure()) return;
    var jit = r[3];
    var jp = 1 + (jit > 0 ? (Math.random() - 0.5) * 2 * jit : 0);
    var jg = 1 + (jit > 0 ? (Math.random() - 0.5) * 0.3 : 0);
    var d = Math.max(0, delay || 0);
    var t0 = ctx.currentTime + d;
    var rises = code === POINTS_CODE;
    var layers = r[4](rises ? pointsRise.peek(t0) : param || 0);
    var dur = 0;
    for (var i = 0; i < layers.length; i++) dur = Math.max(dur, layers[i].at + 0.002 + layers[i].dur * 1.5);
    var handle = [];
    var res = theMix.request(code, t0, dur, ctx.currentTime, handle);
    if (!res.play) { drop(res.reason); return; }
    res.cut.forEach(cutHandle);
    if (rises) pointsRise.commit(t0);
    stats.played++;
    for (var j = 0; j < layers.length; j++) layer(layers[j], t0, jp, jg, FAM[r[1]], gainScale * res.gain, handle);
  }

  function drop(reason) { stats.dropped[reason] = (stats.dropped[reason] || 0) + 1; }

  function count(code) { stats.calls[code] = (stats.calls[code] || 0) + 1; }

  function play(code, param, delay) {
    try {
      if (typeof code !== "number" || !CODES[code]) { stats.unknown++; return; }
      count(code);
      if (blurred || (typeof document !== "undefined" && document.hidden)) { drop("blur"); return; }
      voice(code, param, delay, 1);
    } catch (e) { /* never into the game */ }
  }

  function keyClick() {
    try {
      if (!settings.typing) return;
      if (clickMuted) { drop("muted"); return; }
      count(0);
      voice(0, 0, 0, 1);
    } catch (e) { /* never into the game */ }
  }

  function setClickMuted(m) { clickMuted = !!m; }

  // The Speed-up's whoosh: a ship at speed. Three looped noise layers (a low
  // rumble, a wind band that sweeps up as the speed builds and wobbles, a thin
  // high hiss) on one gain that fades in and out. Started and stopped by
  // setRush; blur or a hidden page silences it (and focus brings it back).
  var RUSH_GAIN = 0.4, RUSH_IN = 0.3, RUSH_OUT = 0.25;

  function rushStart() {
    if (rush || !ensure()) return;
    var t = ctx.currentTime, nodes = [];
    var out = ctx.createGain();
    out.gain.setValueAtTime(0, t);
    out.gain.linearRampToValueAtTime(RUSH_GAIN * FAM.progress, t + RUSH_IN);
    out.connect(master);
    function band(type, f0, f1, q, g) {
      var src = ctx.createBufferSource();
      src.buffer = noiseBuf; src.loop = true;
      var f = ctx.createBiquadFilter();
      f.type = type; f.Q.value = q;
      f.frequency.setValueAtTime(f0, t);
      if (f1 !== f0) f.frequency.exponentialRampToValueAtTime(f1, t + 0.8);
      var lg = ctx.createGain(); lg.gain.value = g;
      src.connect(f); f.connect(lg); lg.connect(out);
      src.start(t, Math.random() * 1.5);
      nodes.push(src);
      return f;
    }
    band("lowpass", 90, 220, 0.9, 1.0);
    var wind = band("bandpass", 500, 1500, 0.9, 0.7);
    band("highpass", 3500, 5000, 0.7, 0.18);
    // the wind wobbles: a slow oscillator on its filter frequency
    var lfo = ctx.createOscillator(), depth = ctx.createGain();
    lfo.frequency.value = 0.9; depth.gain.value = 350;
    lfo.connect(depth); depth.connect(wind.frequency);
    lfo.start(t);
    nodes.push(lfo);
    rush = { out: out, nodes: nodes };
  }

  function rushStop() {
    if (!rush) return;
    var r = rush, t = ctx.currentTime;
    rush = null;
    try {
      r.out.gain.cancelScheduledValues(t);
      r.out.gain.setValueAtTime(r.out.gain.value, t);
      r.out.gain.linearRampToValueAtTime(0, t + RUSH_OUT);
      r.nodes.forEach(function (n) { n.stop(t + RUSH_OUT + 0.02); });
    } catch (e) { /* already stopped */ }
  }

  function isBlurred() { return blurred || (typeof document !== "undefined" && document.hidden); }

  function rushSync() {
    try {
      if (rushWanted && !isBlurred()) rushStart(); else rushStop();
    } catch (e) { /* never into the game */ }
  }

  function setRush(on) { rushWanted = !!on; rushSync(); }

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

  // Blur or a hidden page: new play calls are ignored, sounds already started finish.
  window.addEventListener("blur", function () { blurred = true; rushSync(); });
  window.addEventListener("focus", function () { blurred = false; rushSync(); });

  window.TypeWizardAudio = {
    play: play,
    setClickMuted: setClickMuted,
    setRush: setRush,
    layers: function (code, param) { return CODES[code][4](param || 0); },
    mix: { create: createMix, createRise: createRise, tier: tierOf, masterGain: masterGain, FAM: FAM },
    keyClick: keyClick,
    resume: resume,
    configure: configure,
    stats: stats,
    codes: CODES.map(function (r) { return r[0]; })
  };
})();
