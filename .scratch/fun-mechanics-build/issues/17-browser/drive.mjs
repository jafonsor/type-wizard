// usage: node drive.mjs BASE OUTDIR  (loss Summary, paused notice; the winning screen needs the local build, see the ticket comments)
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


const overWait = async (what, max = 240) => { for (let i = 0; i < max; i++) { const st = await state(); if (st.phase === "Over") return st; await sleep(1000); } throw new Error("no Over: " + what); };
const startRound = async () => { for (const c of "play") await key(c); for (let i = 0; i < 20; i++) { await sleep(300); if ((await state()).phase === "Running") return; } throw new Error("no Round"); };
await resize(1280, 720); await open();
console.log("start", (await state()).phase, "screens in DOM:", await evalJs(`document.querySelectorAll('.round-summary,.paused-overlay').length`));
await startRound(); await sleep(1500);
// paused notice: blur, shot, focus, key resumes
await evalJs(`window.dispatchEvent(new Event('blur')); true`); await sleep(500);
let st = await state(); console.log("blurred: paused", st.paused, "overlay elements", await evalJs(`document.querySelectorAll('.paused-overlay').length`));
await shot("01-paused");
await evalJs(`window.dispatchEvent(new Event('focus')); true`); await sleep(200);
await key("z"); await sleep(300); st = await state(); console.log("after a key: paused", st.paused, "correct", st.correct, "wrong", st.wrong);
await shot("02-resumed");
st = await overWait("loss"); console.log("over:", JSON.stringify(st.roundResult), "screen", st.overScreen, "stage", st.stage);
await sleep(600); await shot("03-summary");
await named("Enter", "Enter", 13); await sleep(300); st = await state(); console.log("Enter on Summary: phase", st.phase, "menu", m(st));
await key("a"); await key("g"); await sleep(400); st = await state(); console.log("typed ag:", m(st), "correct", st.correct); await shot("04-summary-ag");
await key("x"); await sleep(300); await shot("05-summary-locked");
await named("Tab", "Tab", 9); await sleep(200);
for (const c of "gain") await key(c); // g after Tab: not a word start
await sleep(200); st = await state(); console.log("after Tab+gain (no word starts with g):", m(st));
for (const c of "again") await key(c); await sleep(1500); st = await state(); console.log("typed again: phase", st.phase, "stage", st.stage, "roundPoints", st.roundPoints, "overScreen", st.overScreen);
await shot("06-again-started");
st = await overWait("second loss"); await sleep(600);
const sb = toPx(6, 0, 22); await click(sb.x, sb.y); await sleep(600); st = await state(); console.log("click start: phase", st.phase); await shot("07-start-page");
// narrow window summary is covered by tests; resize shot
console.log("console errors:", JSON.stringify(errors));

ws.close(); chrome.kill(); process.exit(0);
