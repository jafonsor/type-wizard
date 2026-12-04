// usage: node win.mjs BASE OUTDIR  (BASE: a served local build, e.g. http://127.0.0.1:8765/local; plays a Stage 18 Round to the winning screen and the Summary)
import { spawn } from "node:child_process";
import { writeFileSync, mkdirSync, mkdtempSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
const [base, outdir, scenario = "all"] = process.argv.slice(2);
mkdirSync(outdir, { recursive: true });
const port = 9900 + Math.floor(Math.random() * 90);
const profile = mkdtempSync(join(tmpdir(), "tw-chrome-"));
const chrome = spawn("/Applications/Google Chrome.app/Contents/MacOS/Google Chrome", [
  "--headless=new", `--remote-debugging-port=${port}`, `--user-data-dir=${profile}`,
  "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist",
  "--no-first-run", "--no-default-browser-check", "about:blank"], { stdio: "ignore" });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
async function targetWs() { for (let i = 0; i < 60; i++) { try { const l = await (await fetch(`http://127.0.0.1:${port}/json/list`)).json(); const p = l.find((t) => t.type === "page"); if (p) return p.webSocketDebuggerUrl; } catch {} await sleep(250); } throw new Error("no chrome"); }
const ws = new WebSocket(await targetWs()); await new Promise((r) => (ws.onopen = r));
let id = 0; const pending = new Map(); const errors = [];
ws.onmessage = (m) => { const d = JSON.parse(m.data); if (d.id && pending.has(d.id)) { pending.get(d.id)(d); pending.delete(d.id); } else if (d.method === "Runtime.exceptionThrown") errors.push(JSON.stringify(d.params.exceptionDetails.exception?.description ?? d.params.exceptionDetails.text)); else if (d.method === "Runtime.consoleAPICalled" && d.params.type === "error") errors.push(d.params.args.map((a) => a.value ?? a.description).join(" ")); };
const send = (method, params = {}) => new Promise((res, rej) => { const i = ++id; pending.set(i, (d) => (d.error ? rej(new Error(JSON.stringify(d.error))) : res(d.result))); ws.send(JSON.stringify({ id: i, method, params })); });
const evalJs = async (e) => { const r = await send("Runtime.evaluate", { expression: e, returnByValue: true, awaitPromise: true }); if (r.exceptionDetails) throw new Error(JSON.stringify(r.exceptionDetails)); return r.result.value; };
const state = async () => JSON.parse(await evalJs(`JSON.stringify(window.TypeWizardGame.state())`));
const shot = async (name, clip) => { const r = await send("Page.captureScreenshot", { format: "png", ...(clip ? { clip } : {}) }); writeFileSync(join(outdir, name + ".png"), Buffer.from(r.data, "base64")); console.log("shot", name); };
const key = async (ch) => { const up = ch >= "A" && ch <= "Z"; await send("Input.dispatchKeyEvent", { type: "keyDown", key: ch, text: ch, code: "Key" + ch.toUpperCase(), modifiers: up ? 8 : 0 }); await send("Input.dispatchKeyEvent", { type: "keyUp", key: ch, code: "Key" + ch.toUpperCase() }); };
const named = async (k, code, vk = 0) => { await send("Input.dispatchKeyEvent", { type: "keyDown", key: k, code, windowsVirtualKeyCode: vk }); await send("Input.dispatchKeyEvent", { type: "keyUp", key: k, code }); };
const click = async (x, y) => { await send("Input.dispatchMouseEvent", { type: "mouseMoved", x, y }); await send("Input.dispatchMouseEvent", { type: "mousePressed", x, y, button: "left", clickCount: 1 }); await send("Input.dispatchMouseEvent", { type: "mouseReleased", x, y, button: "left", clickCount: 1 }); };
let W = 1280, H = 720;
const resize = async (w, h, dpr = 1) => { W = w; H = h; await send("Emulation.setDeviceMetricsOverride", { width: w, height: h, deviceScaleFactor: dpr, mobile: false }); };
// a menu point (menu units, +y up) to pixels, at the menu's width
const scaleFor = (menuW) => Math.min(1, (W / H) * 26 / menuW);
const toPx = (x, y, menuW) => { const s = scaleFor(menuW); return { x: W / 2 + x * s * H / 26, y: H / 2 - y * s * H / 26 }; };
const m = (st) => JSON.stringify(st.menu);
await send("Page.enable"); await send("Runtime.enable");
const open = async (settings) => {
  await send("Page.navigate", { url: "about:blank" }); await sleep(200);
  await send("Page.navigate", { url: base + "/?hook" }); await sleep(3000);
  if (settings !== undefined) { await evalJs(`localStorage.setItem('typewizard.save', ${JSON.stringify(settings)}); true`); await send("Page.navigate", { url: base + "/?hook" }); await sleep(3000); }
};





const menuW = 46;
const order = ["hull", "ward", "drag", "loot", "repair"];
const cardPx = (word, dy = 0) => toPx((order.indexOf(word) - 2) * 9.2, 6.1 + dy, menuW);
await resize(1280, 720); await open();
for (const c of "play") await key(c);
let st;
for (let i = 0; i < 20; i++) { await sleep(300); st = await state(); if (st.phase === "Running") break; }
const word = (e) => e.mini ? e.mini.words[0] : e.word;
async function playUntil(cond, limit) {
  const t0 = Date.now();
  while (Date.now() - t0 < limit) {
    st = await state(); if (st.phase === "Over" || cond(st)) return st;
    if (st.stageStatus !== "fighting") { await sleep(150); continue; }
    let ch = null;
    if (st.focus) { const e = st.enemies.find((x) => x.id === st.focus.enemy); if (e) ch = word(e)[st.focus.k]; }
    else if (st.enemies.length) { const e = [...st.enemies].sort((a, b) => a.distance - b.distance)[0]; ch = word(e)[0]; }
    if (ch) await key(ch); else await sleep(80);
    await sleep(40);
  }
  return st;
}

const buyAll = async (label) => {
  // buy what can be afforded, in the cards' order, as often as possible
  for (let round = 0; round < 6; round++) {
    let bought = false;
    for (const w of ["ward", "drag", "loot", "hull"]) {
      const before = await state(); const money = before.roundPoints - before.pointsSpent;
      for (const c of w) await key(c); await sleep(250);
      const after = await state();
      if (after.pointsSpent > before.pointsSpent) { bought = true; console.log(label, "bought", w, "for", after.pointsSpent - before.pointsSpent, "money was", money); }
    }
    if (!bought) break;
  }
  st = await state();
  console.log(label, "ranks grace/slow/points/life", st.graceRanks, st.slowRanks, st.pointsRanks, st.lifeRanks, "spent", st.pointsSpent, "of", st.roundPoints);
};
st = await playUntil((s) => s.stageStatus === "break", 230000);
await sleep(500); await buyAll("break1");
await shot("10-break1-after");
for (const [w2, h, dp, n] of [[600, 400, 1, "small"], [420, 820, 2, "tall"], [1920, 1080, 1, "big"], [1000, 1000, 1, "square"], [1100, 720, 1, "narrowish"]]) { await resize(w2, h, dp); await sleep(500); await shot("11-" + n); }
await resize(1280, 720); await sleep(300);
for (const c of "next") await key(c); await sleep(600);
st = await playUntil((s) => s.stageStatus === "break", 230000);
await sleep(500); st = await state();
console.log("break2: stage", st.stage, "points", st.roundPoints, "spent", st.pointsSpent, "lives", st.lives, "/", st.maxLives);
await shot("12-break2-before");
await buyAll("break2");
await shot("13-break2-after");
for (const c of "next") await key(c); await sleep(600);
// speed: free enemy, distance change over a second (typing nothing)
await sleep(1000);
for (let i = 0; i < 160; i++) { st = await state(); if (st.stageStatus === "fighting" && st.enemies.length && st.enemies[0].distance > 6) break; await sleep(250); }
const e0 = st.enemies[0] || { id: -1, distance: 0 }; const d0 = e0.distance; const ta = Date.now();
await sleep(1000); const st2 = await state(); const e1 = st2.enemies.find((x) => x.id === e0.id);
const spd = (d0 - (e1 ? e1.distance : d0)) / ((Date.now() - ta) / 1000);
console.log("stage", st.stage, "enemy speed ~", spd.toFixed(3), "expected", (1 + 0.025 * (st.stage - 1)) * (1 - 0.04 * st2.slowRanks), "(slowRanks", st2.slowRanks + ")");
// stop typing: wait for the first Hit and read the Grace Period
let lives0 = st2.lives, grace = null;
for (let i = 0; i < 400; i++) { st = await state(); if (st.lives < lives0) { grace = st.graceRemaining; break; } await sleep(100); }
console.log("hit: lives", lives0, "->", st.lives, "graceRemaining just after", grace, "graceRanks", st.graceRanks, "expected about", 2 + 0.25 * st.graceRanks);
await shot("14-after-hit");
const t2 = Date.now();
while (Date.now() - t2 < 150000) { st = await state(); if (st.phase === "Over") break; await sleep(1000); }
await sleep(800); st = await state(); console.log("over:", st.phase, st.overScreen, "points", st.roundPoints);
await shot("15-summary");
for (const [w2, h, dp, n] of [[600, 400, 1, "small"], [420, 820, 2, "tall"]]) { await resize(w2, h, dp); await sleep(500); await shot("16-summary-" + n); }
console.log("console errors:", JSON.stringify(errors));
ws.close(); chrome.kill(); process.exit(0);
