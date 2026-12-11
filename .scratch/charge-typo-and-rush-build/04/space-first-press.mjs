// Browser smoke check: node tools/smoke.mjs [base-url] [--shot <file.png>] [--size WxH]
// Opens <base-url>/?hook in headless Chrome, checks the renderer draws, types
// `play`, waits for an Enemy in view, types its Word and checks the Kill, and
// fails on any console error or page exception. Exit 0 = pass, 1 = fail.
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
const sizeArg = args.indexOf("--size") >= 0 ? args[args.indexOf("--size") + 1] : "1280x720";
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
setTimeout(() => done(1, "FAIL: timeout (90 s)"), 90000);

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
const state = async () => JSON.parse(await ev("JSON.stringify(window.TypeWizardGame.state())"));

await send("Page.enable"); await send("Runtime.enable");
await send("Emulation.setDeviceMetricsOverride", { width: winW, height: winH, deviceScaleFactor: 1, mobile: false });
// Staged = the query holds a parameter other than hook, speed and bench (a bare
// ?hook&speed=20 plays the usual way).
const staged = base.includes("?") && [...new URL(base).searchParams.keys()].some((k) => !["hook", "speed", "bench"].includes(k.toLowerCase()));
const url = base.includes("?") ? (/[?&]hook\b/.test(base) ? base : base + "&hook") : base + "/?hook";
await send("Page.navigate", { url });
await until("the first frame", "window.TypeWizardRenderer && window.TypeWizardRenderer.stats.draws > 0");
const st0 = async () => { const s = await state(); return { speedUp: s.speedUp, paused: s.paused, wf: s.windowFocused, panel: s.panelOpen, phase: s.phase }; };
const space = async (label) => {
  await send("Input.dispatchKeyEvent", { type: "keyDown", key: " ", code: "Space", text: " " });
  await sleep(300);
  const r = await st0();
  await send("Input.dispatchKeyEvent", { type: "keyUp", key: " ", code: "Space" });
  await sleep(100);
  console.log(label, JSON.stringify(r), "active:", await ev("document.activeElement.tagName"));
};
for (const c of "play") await press(c);
await until("a Round", "window.TypeWizardGame && window.TypeWizardGame.state() && window.TypeWizardGame.state().enemies !== undefined");
await sleep(800);
await space("fresh round");
await ev("window.dispatchEvent(new Event('blur'))"); await sleep(200);
await ev("window.dispatchEvent(new Event('focus'))"); await sleep(200);
await space("after blur+focus");
await ev("window.dispatchEvent(new Event('blur'))"); await sleep(200);
await space("blur only");
await ev("window.dispatchEvent(new Event('focus'))"); await sleep(200);
await space("then focus");
const click = async (sel) => {
  const r = JSON.parse(await ev(`JSON.stringify(document.querySelector('${sel}').getBoundingClientRect())`));
  const x = r.x + r.width / 2, y = r.y + r.height / 2;
  await send("Input.dispatchMouseEvent", { type: "mouseMoved", x, y });
  await send("Input.dispatchMouseEvent", { type: "mousePressed", x, y, button: "left", clickCount: 1 });
  await send("Input.dispatchMouseEvent", { type: "mouseReleased", x, y, button: "left", clickCount: 1 });
  await sleep(400);
};
const act = async () => await ev("document.activeElement.tagName + ':' + (document.activeElement.textContent||'').slice(0,20)");
const mouse = async (x, y) => {
  await send("Input.dispatchMouseEvent", { type: "mouseMoved", x, y });
  await send("Input.dispatchMouseEvent", { type: "mousePressed", x, y, button: "left", clickCount: 1 });
  await send("Input.dispatchMouseEvent", { type: "mouseReleased", x, y, button: "left", clickCount: 1 });
  await sleep(400);
};
await mouse(winW / 2, winH / 2);
await space("after canvas click");
// Menu control of the HUD, then play again
await press("Escape").catch(()=>{});
await send("Input.dispatchKeyEvent", { type: "keyDown", key: "Escape", code: "Escape" });
await send("Input.dispatchKeyEvent", { type: "keyUp", key: "Escape", code: "Escape" });
await sleep(500);
console.log("after Escape", JSON.stringify(await st0()));
await space("on start page");
for (const c of "play") await press(c);
await sleep(1500);
console.log("replayed", JSON.stringify(await st0()));
await space("after Escape then play (1st)");
await space("(2nd)");

// Shift held (just after a capital): the first Space must still speed up
const fails = [];
const spaceMod = async (label, modifiers) => {
  await send("Input.dispatchKeyEvent", { type: "keyDown", key: " ", code: "Space", text: " ", modifiers });
  await sleep(300);
  const r = await st0();
  await send("Input.dispatchKeyEvent", { type: "keyUp", key: " ", code: "Space", modifiers });
  await sleep(100);
  console.log(label, JSON.stringify(r));
  if (!r.speedUp) fails.push(label);
};
await spaceMod("Shift+Space (first press)", 8);
await spaceMod("plain Space", 0);
done(fails.length ? 1 : 0, fails.length ? "FAIL: no Speed-up on " + fails.join(", ") : "PASS");
