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
if (staged) {
  await until("the state hook", "window.TypeWizardGame && window.TypeWizardGame.state() && window.TypeWizardGame.state().enemies !== undefined");
  await sleep(1500);
  const st = await state();
  if (shotAt) writeFileSync(shotAt, Buffer.from((await send("Page.captureScreenshot", { format: "png" })).data, "base64"));
  // Nothing is saved while staged: no saved progress in localStorage.
  const stored = JSON.parse(await ev("JSON.stringify(Object.keys(localStorage).filter((k) => k.includes('save')))"));
  if (stored.length) errors.push("a staged page wrote the saved progress: " + stored.join(", "));
  if (errors.length) done(1, "FAIL:\n" + errors.slice(0, 10).join("\n"));
  done(0, `PASS: staged ${JSON.stringify(st.staged)} phase ${st.phase} stage ${st.stage} lives ${st.lives} enemies ${st.enemyCount}`);
}
for (const c of "play") await press(c);
await until("a Round (the state hook)", "window.TypeWizardGame && window.TypeWizardGame.state() && window.TypeWizardGame.state().enemies !== undefined");
await until("an Enemy in view", "window.TypeWizardGame.state().enemies.some((e) => e.distance < 9.5)", 45000);
const target = (await state()).enemies.filter((e) => e.distance < 9.5).sort((a, b) => a.distance - b.distance)[0];
const kills0 = (await state()).kills;
for (const c of target.word) await press(c);
await until(`the Kill of "${target.word}"`, `window.TypeWizardGame.state().kills > ${kills0}`, 10000);
await sleep(300);
if (shotAt) writeFileSync(shotAt, Buffer.from((await send("Page.captureScreenshot", { format: "png" })).data, "base64"));
// The sound (spec "Sound", ticket 06): every letter typed clicked, a Kill sounded, no unknown code.
const audio = JSON.parse(await ev("JSON.stringify(window.TypeWizardAudio && window.TypeWizardAudio.stats)") ?? "null");
if (!audio) errors.push("window.TypeWizardAudio is missing");
else {
  const keyClicks = audio.calls?.[0] ?? 0;
  const typed = "play".length + target.word.length;
  if (keyClicks < typed) errors.push(`key clicks ${keyClicks}, expected at least ${typed}`);
  // The combat sounds (ticket 08): the Kill's Shot fired, an Impact (any of the five) and the explosion.
  const calls = (...codes) => codes.reduce((n, c) => n + (audio.calls?.[c] ?? 0), 0);
  if (calls(1) < 1) errors.push("no Shot fired sound after the Kill");
  if (calls(2, 3, 4, 5, 6) < 1) errors.push("no Impact sound after the Kill");
  if (calls(7) < 1) errors.push("no Enemy explosion sound after the Kill");
  if (audio.unknown !== 0) errors.push(`unknown sound codes: ${audio.unknown}`);
}
const d0 = await ev("window.TypeWizardRenderer.stats.draws"); await sleep(1000);
const fps = (await ev("window.TypeWizardRenderer.stats.draws")) - d0;
if (fps < 1) errors.push("renderer stopped drawing after the Kill");
if (errors.length) done(1, "FAIL:\n" + errors.slice(0, 10).join("\n"));
done(0, `PASS: played, killed "${target.word}", ${fps} draws/s, no console errors`);
