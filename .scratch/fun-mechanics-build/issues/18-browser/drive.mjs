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




const menuW = 26;
const card = (x) => toPx(x, 0, menuW);
await resize(1280, 720); await open();
for (const c of "play") await key(c);
let st;
for (let i = 0; i < 20; i++) { await sleep(300); st = await state(); if (st.phase === "Running") break; }
// let one Enemy Hit so a Life is empty, then type everything down to the Break
const t0 = Date.now();
let bot = false;
while (Date.now() - t0 < 230000) {
  st = await state(); if (st.phase === "Over") break;
  if (st.stageStatus === "break") break;
  if (st.lives < st.maxLives) bot = true;
  if (!bot || st.stageStatus !== "fighting") { await sleep(150); continue; }
  const word = (e) => e.mini ? e.mini.words[0] : e.word;
  let ch = null;
  if (st.focus) { const e = st.enemies.find((x) => x.id === st.focus.enemy); if (e) ch = word(e)[st.focus.k]; }
  else if (st.enemies.length) { const e = [...st.enemies].sort((a, b) => a.distance - b.distance)[0]; ch = word(e)[0]; }
  if (ch) await key(ch); else await sleep(80);
  await sleep(40);
}
await sleep(500); st = await state();
console.log("break: status", st.stageStatus, "stage", st.stage, "points", st.roundPoints, "lives", st.lives, "/", st.maxLives, "menu", m(st));
await shot("01-break");
const p0 = st.roundPoints;
for (const c of "hull") await key(c); await sleep(400); st = await state();
console.log("typed hull: lives", st.lives, "/", st.maxLives, "spent", st.pointsSpent, "ranks", st.lifeRanks, "points", st.roundPoints);
await shot("02-after-hull");
const r = card(8.5); await click(r.x, r.y); await sleep(400); st = await state();
console.log("clicked repair card: lives", st.lives, "/", st.maxLives, "spent", st.pointsSpent, "restores", st.restores);
await shot("03-after-repair");
const before = JSON.stringify(await state());
for (const c of "repair") await key(c); await sleep(300);
st = await state(); console.log("typed repair with ", st.lives, "/", st.maxLives, "-> spent", st.pointsSpent, "restores", st.restores);
for (let i = 0; i < 4; i++) { for (const c of "hull") await key(c); await sleep(200); }
st = await state(); console.log("after more hull attempts: ranks", st.lifeRanks, "maxLives", st.maxLives, "spent", st.pointsSpent, "of", st.roundPoints);
await shot("04-more");
for (const [w, h, d, n] of [[600, 400, 1, "small"], [420, 820, 2, "tall"], [1920, 1080, 1, "big"], [1000, 1000, 1, "square"]]) { await resize(w, h, d); await sleep(500); await shot("05-" + n); }
await resize(1280, 720); await sleep(300);
for (const c of "next") await key(c); await sleep(600); st = await state();
console.log("next: stage", st.stage, "lives", st.lives, "/", st.maxLives, "spent", st.pointsSpent, "status", st.stageStatus);
await shot("06-stage2");
console.log("console errors:", JSON.stringify(errors));
ws.close(); chrome.kill(); process.exit(0);
