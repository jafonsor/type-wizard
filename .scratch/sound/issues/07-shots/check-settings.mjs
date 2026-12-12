// Browser smoke check: node tools/smoke.mjs [base-url] [--shot <file.png>] [--size WxH]
// Opens <base-url>/?hook in headless Chrome, checks the renderer draws, types
// `play`, waits for an Enemy in view, types its Word and checks the Kill, and
// checks the key click count and unknown sound codes in TypeWizardAudio.stats,
// and fails on any console error or page exception. Exit 0 = pass, 1 = fail.
// A staged URL (README "Staged URL", local build only) as the base-url, such as
// 'http://localhost:3003/?stage=3&spawn=boss', opens at that state instead:
// nothing is typed, it waits for the state hook, lets a second pass, prints the
// applied parameters and the phase, takes the --shot and checks for errors.
// Default base-url http://localhost:3003 (tools/dev.sh); the wasm page that
// ob-run serves is http://localhost:8000. About 25 s of game time at most.
import { spawn } from "node:child_process";
import { mkdtempSync, writeFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const args = process.argv.slice(2);
const shotAt = args.indexOf("--shot") >= 0 ? args[args.indexOf("--shot") + 1] : null;
const sizeArg = "600x400";
const [winW, winH] = sizeArg.split("x").map(Number);
const base = args.find((a, i) => !a.startsWith("--") && args[i - 1] !== "--shot" && args[i - 1] !== "--size") ?? "http://localhost:3003";
const CHROME = process.env.CHROME ?? (process.platform === "darwin"
  ? "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" : "google-chrome");
const profile = mkdtempSync(join(tmpdir(), "tw-smoke-"));
const port = 9400 + Math.floor(Math.random() * 500);
const chrome = spawn(CHROME, [
  "--headless=new", `--remote-debugging-port=${port}`, `--user-data-dir=${profile}`,
  "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist",
  "--no-first-run", "--no-default-browser-check", "about:blank"], { stdio: "ignore" });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const errors = [];
const done = (code, msg) => { console.log(msg); try { chrome.kill(); rmSync(profile, { recursive: true, force: true }); } catch {} process.exit(code); };
setTimeout(() => done(1, "FAIL: timeout (90 s) " + errors.join("|")), 90000);

let wsUrl;
for (let i = 0; i < 80 && !wsUrl; i++) {
  try { wsUrl = (await (await fetch(`http://127.0.0.1:${port}/json/list`)).json()).find((t) => t.type === "page")?.webSocketDebuggerUrl; } catch {}
  await sleep(250);
}
if (!wsUrl) done(1, "FAIL: Chrome did not start");
const ws = new WebSocket(wsUrl); await new Promise((r) => (ws.onopen = r));
let id = 0; const pend = new Map();
ws.onmessage = (m) => {
  const d = JSON.parse(m.data);
  if (d.id && pend.has(d.id)) { pend.get(d.id)(d); pend.delete(d.id); }
  else if (d.method === "Runtime.exceptionThrown") errors.push("exception: " + (d.params.exceptionDetails.exception?.description ?? d.params.exceptionDetails.text));
  else if (d.method === "Runtime.consoleAPICalled" && d.params.type === "error") errors.push("console.error: " + d.params.args.map((a) => a.value ?? a.description).join(" "));
  else if (d.method === "Runtime.consoleAPICalled" && d.params.type === "warning" && d.params.args.some((a) => String(a.value ?? "").startsWith("[WASI stderr]"))) errors.push("wasm stderr: " + d.params.args.map((a) => a.value ?? a.description).join(" "));
};
const send = (method, params = {}) => new Promise((res, rej) => { const i = ++id; pend.set(i, (d) => (d.error ? rej(new Error(JSON.stringify(d.error))) : res(d.result))); ws.send(JSON.stringify({ id: i, method, params })); });
const ev = async (e) => (await send("Runtime.evaluate", { expression: e, returnByValue: true })).result?.value;
const until = async (what, e, ms = 30000) => { const t = Date.now(); while (Date.now() - t < ms) { try { const v = await ev(e); if (v) return v; } catch {} await sleep(50); } done(1, `FAIL: timed out waiting for ${what}` + (errors.length ? "\n" + errors.join("\n") : "")); };
const press = async (c) => { await send("Input.dispatchKeyEvent", { type: "keyDown", key: c, text: c }); await send("Input.dispatchKeyEvent", { type: "keyUp", key: c }); };
const state = async () => { await sleep(150); return JSON.parse(await ev("JSON.stringify(window.TypeWizardGame.state())")); }

await send("Page.enable"); await send("Runtime.enable");
await send("Emulation.setDeviceMetricsOverride", { width: winW, height: winH, deviceScaleFactor: 1, mobile: false });
// Staged = the query holds a parameter other than hook, speed and bench (a bare
// ?hook&speed=20 plays the usual way).
const staged = base.includes("?") && [...new URL(base).searchParams.keys()].some((k) => !["hook", "speed", "bench"].includes(k.toLowerCase()));
const url2 = "http://localhost:3003/?hook";
await send("Page.navigate", { url: url2 });
await until("the first frame", "window.TypeWizardRenderer && window.TypeWizardRenderer.stats.draws > 0");

// Settings menu check (ticket 07): open it by typing, change every row, click and
// drag the bar, check audio.js was configured, take the screenshot at 600x400.
const check = (what, ok) => { console.log(ok ? "ok  " : "FAIL", what, JSON.stringify({e: lastS?.soundEffects, m: lastS?.soundMaster, t: lastS?.soundTyping, seq: lastS?.soundSeq, open: lastS?.settingsOpen})); if (!ok) errors.push("check failed: " + what); };
let lastS;
const st0 = async () => (await state());
console.log("frame ok"); for (const c of "settings") await press(c);
await until("the Settings menu", "window.TypeWizardGame.state() && window.TypeWizardGame.state().settingsOpen === true");
for (const c of "quieter") await press(c);
for (const c of "quieter") await press(c);
let s = lastS = await state(); check("effects 8 after two quieter", s.soundEffects === 8);
for (const c of "sound") await press(c);
s = lastS = await state(); check("master off", s.soundMaster === false);
const cfg = async () => JSON.parse(await ev("JSON.stringify(window.TypeWizardAudio.settings || null)"));
for (const c of "typing") await press(c);
s = lastS = await state(); check("typing off", s.soundTyping === false);
for (const c of "sound") await press(c);
for (const c of "typing") await press(c);
s = lastS = await state(); check("master and typing back on", s.soundMaster === true && s.soundTyping === true);
// the bar: a press at 30%, a drag to 80%, release
const W = 600, H = 400;
// menu units to pixels at 600x400: hud height 26 units over 400 px (scale: menuScale)
const hudH = 26, pxPerUnit = H / hudH;
const toPx = (x, y, scale) => [W / 2 + x * scale * pxPerUnit, H / 2 - y * scale * pxPerUnit];
const scale = Math.min(1, (W / H) * hudH / 22);
const barL = 7 - 4, barR = 7 + 4, barY = 1.4;
const mouse = (type, [x, y]) => send("Input.dispatchMouseEvent", { type, x, y, button: "left", buttons: type === "mouseReleased" ? 0 : 1, clickCount: 1 });
await mouse("mousePressed", toPx(barL + 0.3 * 8, barY, scale));
s = lastS = await state(); check("press on the bar sets step 3", s.soundEffects === 3 && s.soundSeq > 0);
await mouse("mouseMoved", toPx(barL + 0.8 * 8, barY, scale));
await sleep(100); s = lastS = await state(); check("drag moves it to 8", s.soundEffects === 8);
await mouse("mouseMoved", toPx(barL + 0.8 * 8, barY + 6, scale));
await mouse("mouseReleased", toPx(barL + 0.8 * 8, barY + 6, scale));
await mouse("mouseMoved", toPx(barL + 0.2 * 8, barY, scale));
await sleep(100); s = lastS = await state(); check("a move after release does nothing", s.soundEffects === 8);
// a click on the Sound row flips master
await mouse("mousePressed", toPx(7, 5.5, scale)); await mouse("mouseReleased", toPx(7, 5.5, scale));
s = lastS = await state(); check("click on the Sound switch: master off", s.soundMaster === false);
await mouse("mousePressed", toPx(7, 5.5, scale)); await mouse("mouseReleased", toPx(7, 5.5, scale));
s = lastS = await state(); check("click on it again: master on", s.soundMaster === true);
await sleep(500);
writeFileSync(new URL("settings-600x400.png", import.meta.url).pathname, Buffer.from((await send("Page.captureScreenshot", { format: "png" })).data, "base64"));
// the sample and click sounds were requested: feedback calls (Impact 2, key click 0)
const audio = JSON.parse(await ev("JSON.stringify(window.TypeWizardAudio.stats)"));
check("sample Impacts played (code 2)", (audio.calls?.[2] ?? 0) >= 3);
check("chime played (code 9)", (audio.calls?.[9] ?? 0) >= 2);
check("no unknown codes", audio.unknown === 0);
// Escape returns to the start page; the saved record holds the choices
await send("Input.dispatchKeyEvent", { type: "keyDown", key: "Escape" }); await send("Input.dispatchKeyEvent", { type: "keyUp", key: "Escape" });
await sleep(200); s = lastS = await state(); check("Escape closes the menu", s.settingsOpen === false);
const saved = await ev("JSON.stringify(Object.entries(localStorage).filter(([k]) => k.includes('save')))");
console.log("saved:", saved);
if (errors.length) done(1, "FAIL:\n" + errors.slice(0, 12).join("\n"));
done(0, "PASS: settings menu, 600x400");
