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
  await evalJs(`localStorage.setItem('typewizard.local.settings', JSON.stringify({startingStage:18,startingLives:99,stage18Length:8,stage18Pace:20,stage18Minis:0,stage18Extra:0,stage18Boss:4,stage18Speed:3})); true`);
  await send("Page.navigate", { url: base + "/?hook" }); await sleep(3000);
  if (settings !== undefined) { await evalJs(`localStorage.setItem('typewizard.save', ${JSON.stringify(settings)}); true`); await send("Page.navigate", { url: base + "/?hook" }); await sleep(3000); }
};



await resize(1280, 720); await open();
let st = await state(); console.log("start page: phase", st.phase, "stage", st.stage);
for (const c of "play") await key(c);
for (let i = 0; i < 20; i++) { await sleep(300); st = await state(); if (st.phase === "Running") break; }
console.log("round: stage", st.stage);
const t0 = Date.now();
while (Date.now() - t0 < 170000) {
  st = await state(); if (st.phase === "Over") break;
  if (st.stageStatus !== "fighting") { await sleep(100); continue; }
  const word = (e) => e.mini ? e.mini.words[0] : e.word;
  let ch = null;
  if (st.focus) { const e = st.enemies.find((x) => x.id === st.focus.enemy); if (e) ch = word(e)[st.focus.k]; }
  else if (st.enemies.length) { const e = [...st.enemies].sort((a, b) => a.distance - b.distance)[0]; ch = word(e)[0]; }
  if (ch) await key(ch); else await sleep(80);
  await sleep(40);
}
st = await state(); console.log("phase", st.phase, "screen", st.overScreen, "result", JSON.stringify(st.roundResult), "stage", st.stage, "lives", st.lives);
await sleep(300); await shot("10-win-wait");
st = await state(); console.log("0.3 s after the win:", st.overScreen);
await sleep(1400); st = await state(); console.log("1.7 s after the win:", st.overScreen); await shot("11-winning");
await named("Enter", "Enter", 13); await sleep(300); st = await state(); console.log("Enter on winning: screen", st.overScreen, "phase", st.phase);
await key("s"); await key("u"); await sleep(400); await shot("12-winning-su");
for (const c of "mmary") await key(c); await sleep(500); st = await state(); console.log("typed summary:", st.overScreen, m(st));
await shot("13-summary-won");
await named("Escape", "Escape", 27); await sleep(500); st = await state(); console.log("Escape on Summary: phase", st.phase);
await shot("14-start-after-win");
console.log("save", await evalJs(`localStorage.getItem('typewizard.local.save')`));
// a second win, to leave from the winning screen with Escape
console.log("console errors:", JSON.stringify(errors));
ws.close(); chrome.kill(); process.exit(0);
